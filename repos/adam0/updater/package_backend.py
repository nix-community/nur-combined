from __future__ import annotations

import base64
import json
import logging
import re
import subprocess
import tempfile
from pathlib import Path

from .manifest import latest_release_prefix_for_url, package_has_manifest_updater
from .models import PackageRef, PackageState, UpdateResult
from .nix import read_state
from .process import CommandError, run
from .transactions import FileTransaction, paths_owned_by
from .validation import validate_transition
from .versions import branch_parts

logger = logging.getLogger(__name__)


def update_package(
    ref: PackageRef, *, dry_run: bool = False, timeout: str | None = None
) -> UpdateResult:
    logger.info("updating %s from %s", ref.attr_path, ref.file_path)
    if package_update_disabled(ref.file_path):
        logger.info("skipping %s: package disables updater", ref.attr_path)
        return UpdateResult(ref.attr_path, "skipped", "package disables updater")

    manifest = package_has_manifest_updater(ref.file_path)
    if manifest:
        logger.info("skipping %s: manifest updater owns %s", ref.attr_path, manifest)
        return UpdateResult(ref.attr_path, "skipped", f"manifest updater owns {manifest}")

    owned_roots = package_owned_roots(ref.file_path)
    before = read_state(ref.source_kind, ref.attrset, ref.attr)

    update_mode = before.version_mode
    with FileTransaction(owned_roots) as transaction:
        try:
            if (
                before.version_mode == "branch"
                and before.src_rev
                and before.src_url
                and before.src_url.startswith("https://tangled.org/")
            ):
                if _update_tangled_revision(ref.file_path, before, timeout=timeout):
                    update_mode = "skip"
                    _run_nix_update(ref, update_mode, timeout=timeout)
            else:
                _run_nix_update(
                    ref, update_mode, timeout=timeout, version_regex=_tag_version_regex(before)
                )
        except CommandError as error:
            logger.info("nix-update failed for %s:\n%s", ref.attr_path, error.details)
            return UpdateResult(ref.attr_path, "skipped", f"nix-update failed: {error}")

        verification = _update_source_with_verification(ref, before, update_mode, timeout=timeout)
        if verification:
            logger.info("source hash verification failed for %s", ref.attr_path)
            return UpdateResult(ref.attr_path, "failed", verification)

        after = read_state(ref.source_kind, ref.attrset, ref.attr)
        changed = transaction.new_changed_files()
        owned_changed, unrelated = paths_owned_by(changed, owned_roots)
        release_prefix = latest_release_prefix_for_url(after.src_url)
        if _preserve_unproven_branch_prefix(ref.file_path, before, after, release_prefix):
            after = read_state(ref.source_kind, ref.attrset, ref.attr)
            changed = transaction.new_changed_files()
            owned_changed, unrelated = paths_owned_by(changed, owned_roots)
        validation = validate_transition(
            before,
            after,
            package_files_changed=bool(owned_changed),
            unrelated_files_changed=bool(unrelated),
            release_prefix=release_prefix,
        )
        if not validation.accepted:
            return UpdateResult(ref.attr_path, validation.status, validation.reason)

        if validation.dependency_hash_refresh_allowed:
            try:
                _refresh_source_files(ref, after)
            except (OSError, ValueError) as error:
                return UpdateResult(ref.attr_path, "failed", f"source file refresh failed: {error}")
            try:
                _refresh_dependency_hashes(ref, timeout=timeout)
            except CommandError as error:
                logger.warning(
                    "dependencyHash refresh failed for %s:\n%s", ref.attr_path, error.details
                )
                return UpdateResult(
                    ref.attr_path, "failed", f"dependencyHash refresh failed: {error}"
                )

        changed_after_refresh = transaction.new_changed_files()
        owned_changed, unrelated = paths_owned_by(changed_after_refresh, owned_roots)
        if unrelated:
            return UpdateResult(
                ref.attr_path,
                "invalid",
                "hash refresh changed files outside package ownership",
            )

        if dry_run:
            return UpdateResult(
                ref.attr_path,
                "updated",
                f"{validation.reason} (dry-run)",
                sorted(owned_changed),
            )
        transaction.commit()
        return UpdateResult(ref.attr_path, "updated", validation.reason, sorted(owned_changed))


def _refresh_source_files(ref: PackageRef, state: PackageState) -> None:
    """Copy declared vendored files from the verified source into the package."""
    if not state.source_files:
        return
    if not state.src_path or ref.file_path.name != "default.nix":
        raise ValueError("updateSourceFiles requires a source and a directory package")
    source = Path(state.src_path).resolve()
    package = ref.file_path.parent.resolve()
    for name in state.source_files:
        relative = Path(name)
        if relative.is_absolute() or ".." in relative.parts or relative == Path("."):
            raise ValueError(f"invalid source file path: {name}")
        upstream = (source / relative).resolve()
        vendored = (package / relative).resolve()
        if not upstream.is_relative_to(source) or not vendored.is_relative_to(package):
            raise ValueError(f"source file escapes its root: {name}")
        if not vendored.is_file():
            raise ValueError(f"vendored source file must already exist: {name}")
        vendored.write_bytes(upstream.read_bytes())


def _update_source_with_verification(
    ref: PackageRef, before: PackageState, update_mode: str, *, timeout: str | None
) -> str | None:
    """Return a failure reason when a source written by nix-update cannot be reproduced.

    Feeds the freshly written source back through nix once more, so a hash that nix
    cannot reproduce for the recorded reference is never handed to a commit. A stale
    hash (for example an upstream tag that moved after the previous update) is retried
    by recomputing the source, and only reported when the retry cannot fix it.
    """
    after = read_state(ref.source_kind, ref.attrset, ref.attr)
    source_changed = (
        after.src_hash != before.src_hash
        or after.src_rev != before.src_rev
        or after.src_url != before.src_url
    )
    if not source_changed:
        return None

    reason = _verify_source_hash(ref, timeout=timeout)
    if reason is None or "hash mismatch" not in reason:
        return reason

    logger.info("source hash of %s does not match its source, re-running nix-update", ref.attr_path)
    try:
        _run_nix_update(ref, update_mode, timeout=timeout, version_regex=_tag_version_regex(before))
    except CommandError as error:
        return f"source hash verification failed and re-update failed: {error}"

    reason = _verify_source_hash(ref, timeout=timeout)
    return None if reason is None else f"source hash verification failed: {reason}"


def _verify_source_hash(ref: PackageRef, *, timeout: str | None) -> str | None:
    """Fetch the recorded source of a package and report a hash that does not match it."""
    if not read_state(ref.source_kind, ref.attrset, ref.attr).src_hash:
        return None

    if ref.source_kind == "flake":
        command = ["nix", "build", "--no-link", f".#{ref.attr_path}.src"]
    else:
        command = ["nix-build", "default.nix", "-A", f"{ref.attr_path}.src", "--no-out-link"]
    result = run(command, check=False, timeout=timeout)
    return None if result.returncode == 0 else _source_failure_line(result)


def _source_failure_line(result: subprocess.CompletedProcess[str]) -> str:
    details = result.stderr.strip() or result.stdout.strip()
    lines = [line.strip() for line in details.splitlines() if line.strip()]
    mismatch = next((line for line in lines if "hash mismatch" in line), None)
    if mismatch:
        return mismatch
    failed = next((line for line in lines if "error:" in line), None)
    return failed or (lines[-1] if lines else "source fetch failed")


def package_owned_roots(file_path: Path) -> list[Path]:
    roots = [file_path]
    if file_path.name == "default.nix":
        roots.append(file_path.parent)
    roots.extend(sorted(file_path.parent.glob("*.json")))
    return roots


def package_hash_files(file_path: Path) -> list[Path]:
    """Nix files of a package that can declare hashes for its dependencies."""
    files = {file_path}
    for root in package_owned_roots(file_path):
        if root.is_dir():
            files.update(path for path in root.rglob("*.nix") if path.is_file())
    return sorted(path for path in files if path.suffix == ".nix")


def package_update_disabled(file_path: Path) -> bool:
    return bool(re.search(r"\bupdateScript\s*=\s*null\s*;", file_path.read_text()))


def _preserve_unproven_branch_prefix(
    file_path: Path,
    before: PackageState,
    after: PackageState,
    release_prefix: str | None,
) -> bool:
    before_parts = branch_parts(before.version)
    after_parts = branch_parts(after.version)
    if not before_parts or not after_parts:
        return False

    before_prefix, _ = before_parts
    after_prefix, after_date = after_parts
    source_changed = before.src_rev != after.src_rev or before.src_url != after.src_url
    if not source_changed or before_prefix == after_prefix or after_prefix == release_prefix:
        return False

    version = f"{before_prefix}-unstable-{after_date}"
    text = file_path.read_text()
    updated = re.sub(r'version = "[^"]+";', f'version = "{version}";', text, count=1)
    if updated == text:
        return False
    file_path.write_text(updated)
    return True


def _update_tangled_revision(file_path: Path, before: PackageState, *, timeout: str | None) -> bool:
    repository_url = (before.src_url or "").split("/archive/", 1)[0]
    with tempfile.TemporaryDirectory(prefix="nur-tangled-") as directory:
        checkout = Path(directory) / "source"
        run(["git", "clone", "--depth=1", repository_url, str(checkout)], timeout=timeout)
        revision, date = (
            run(["git", "show", "-s", "--format=%H%n%cs", "HEAD"], cwd=checkout, timeout=timeout)
            .stdout.strip()
            .splitlines()
        )
    if revision == before.src_rev:
        return False
    # The shallow clone has no tags, so the prefix comes from the remote's release tags.
    parts = branch_parts(before.version)
    prefix = latest_release_prefix_for_url(before.src_url) or (
        parts[0] if parts else before.version
    )
    text = file_path.read_text()
    text, revision_count = re.subn(
        r'rev = "' + re.escape(before.src_rev or "") + r'";',
        f'rev = "{revision}";',
        text,
        count=1,
    )
    text, version_count = re.subn(
        r'version = "' + re.escape(before.version) + r'";',
        f'version = "{prefix}-unstable-{date}";',
        text,
        count=1,
    )
    if not revision_count or not version_count:
        raise ValueError(f"cannot locate Tangled revision/version in {file_path}")
    file_path.write_text(text)
    return True


def _tag_version_regex(state: PackageState) -> str | None:
    """Match only the release tags a stable package can move to.

    Monorepos tag each member separately (cargo-bp-v0.6.1 beside battery-pack-v0.6.1),
    and nix-update otherwise takes the whole tag as the version, so a pin of
    `<prefix><version>` keeps that prefix. A `tag =` pin evaluates to
    `refs/tags/<tag>`, while nix-update matches the bare tag name, so that ref prefix
    is dropped. A plain numbered version (2.1.0) only moves to another plain number:
    nix-update would otherwise rank date tags (2026.03.19-7) or prereleases above it.
    """
    rev, version = state.src_rev, state.version
    if state.version_mode != "stable" or not version:
        return None
    prefix = None
    if rev and rev.endswith(version):
        prefix = rev[: -len(version)].removeprefix("refs/tags/")
    if re.fullmatch(r"\d+(?:\.\d+)*", version):
        number = r"(\d+(?:\.\d+)*)"
        if prefix in (None, "", "v"):
            return f"^v?{number}$"
        return f"^{re.escape(prefix)}{number}$"
    if prefix in (None, "", "v"):
        return None
    return f"^{re.escape(prefix)}(.+)$"


def _run_nix_update(
    ref: PackageRef,
    version_mode: str,
    *,
    timeout: str | None,
    version_regex: str | None = None,
) -> None:
    update_mode = "unstable" if version_mode == "stable" else version_mode
    extra = [f"--version-regex={version_regex}"] if version_regex else []
    if ref.source_kind == "flake":
        command = [
            "nix",
            "run",
            ".#nix-update",
            "--",
            "--flake",
            "--use-github-releases",
            f"--version={update_mode}",
            *extra,
            ref.attr_path,
        ]
    else:
        command = [
            "nix",
            "run",
            ".#nix-update",
            "--",
            "-f",
            "default.nix",
            f"--version={update_mode}",
            *extra,
            ref.attr_path,
        ]
    run(command, timeout=timeout)


# Declarations of a dependency's own fixed-output hash, never the source pin.
_DECLARED_HASH_RE = re.compile(
    r"(?:(?:dependencyHash|vendorHash|cargoHash|npmDepsHash)\s*=\s*"
    r"|fetchYarnDeps\s*\{[^}]*?hash\s*=\s*)"
    r'"(?P<hash>sha256-[A-Za-z0-9+/=]+)"'
)
_MISMATCH_RE = re.compile(
    r"specified:\s*(sha256-[A-Za-z0-9+/=]+)\s*\n\s*got:\s*(sha256-[A-Za-z0-9+/=]+)"
)


def _fake_hash(index: int) -> str:
    """A valid sha256 that no derivation produces, distinct for every declaration."""
    return "sha256-" + base64.b64encode(index.to_bytes(32, "big")).decode()


def _fake_declared_hashes(paths: list[Path], fakes: dict[str, str]) -> None:
    """Replace every declared dependency hash with a fake one, forcing a derivation.

    A fixed-output derivation the store already holds is reused instead of derived, which
    hides the stale tree of an earlier source revision, so each declaration has to be
    forced through a build before its hash can be trusted.
    """
    index = 0

    def replace(match: re.Match[str]) -> str:
        nonlocal index
        declared = match.group("hash")
        fake = _fake_hash(index)
        index += 1
        fakes[fake] = declared
        return match.group(0).replace(f'"{declared}"', f'"{fake}"')

    for path in paths:
        text, count = _DECLARED_HASH_RE.subn(replace, path.read_text())
        if count:
            path.write_text(text)


def _write_reported_hashes(
    result: subprocess.CompletedProcess[str], paths: list[Path], fakes: dict[str, str]
) -> bool:
    """Write the hash nix derived for every faked declaration it reported."""
    written = False
    for declared, derived in _MISMATCH_RE.findall(result.stderr + result.stdout):
        if declared not in fakes:
            continue
        for path in paths:
            text = path.read_text()
            if f'"{declared}"' not in text:
                continue
            path.write_text(text.replace(f'"{declared}"', f'"{derived}"'))
            fakes.pop(declared)
            written = True
            break
    return written


def _restore_unresolved_hashes(paths: list[Path], fakes: dict[str, str]) -> None:
    """Put the declared hash back wherever no build derived its fake."""
    for path in paths:
        text = path.read_text()
        restored = text
        for fake, declared in fakes.items():
            if f'"{fake}"' not in restored:
                continue
            logger.info("no build derived the dependency hash %s of %s, keeping it", declared, path)
            restored = restored.replace(f'"{fake}"', f'"{declared}"')
        if restored != text:
            path.write_text(restored)


def _refresh_dependency_hashes(ref: PackageRef, *, timeout: str | None) -> bool:
    """Rewrite the dependency hashes that a changed source invalidates.

    Returns whether any declaration changed. Nix reports a hash mismatch only while
    deriving, so every declared dependency hash is faked first to force a derivation
    instead of accepting a stale tree from the store. Nix reports one failing derivation
    per failing derivation, so reported hashes are written back until no derivation
    carries a fake hash. Only those fixed-output derivations are built, never the package
    itself, so a slow package build cannot run out the update timeout. A declaration that
    no derivation carries, such as one for a package member the current system does not
    build, keeps the hash it had.
    """
    paths = [
        path
        for path in package_hash_files(ref.file_path)
        if _DECLARED_HASH_RE.search(path.read_text())
    ]
    if not paths:
        return False

    originals = {path: path.read_text() for path in paths}
    fakes: dict[str, str] = {}
    try:
        _fake_declared_hashes(paths, fakes)
        for _attempt in range(len(fakes) + 1):
            result = _build_with_fake_hash(ref, fakes, timeout=timeout)
            if result.returncode == 0:
                _restore_unresolved_hashes(paths, fakes)
                return any(path.read_text() != originals[path] for path in paths)
            if not _write_reported_hashes(result, paths, fakes):
                raise CommandError(["refresh-dependency-hash", ref.attr_path], result)
        raise CommandError(["refresh-dependency-hash", ref.attr_path], result)
    finally:
        _restore_unresolved_hashes(paths, fakes)


def _build_with_fake_hash(
    ref: PackageRef, fakes: dict[str, str], *, timeout: str | None
) -> subprocess.CompletedProcess[str]:
    """Build the fixed-output derivations of a package that still carry a fake hash.

    Every one of them fails with a hash mismatch, and --keep-going reports them all in
    one pass. With none left, nothing is built and the refresh is complete.
    """
    targets = _fake_hash_derivations(ref, fakes)
    if not targets:
        return subprocess.CompletedProcess([], 0, "", "")
    return run(
        ["nix", "build", "--no-link", "--keep-going", *(f"{drv}^*" for drv in targets)],
        timeout=timeout,
        check=False,
    )


def _fake_hash_derivations(ref: PackageRef, fakes: dict[str, str]) -> list[str]:
    """Store paths of the derivations in a package's closure whose output hash is fake."""
    if not fakes:
        return []
    if ref.source_kind == "flake":
        drv_path = run(["nix", "eval", "--raw", f".#{ref.attr_path}.drvPath"]).stdout.strip()
    else:
        drv_path = run(["nix-instantiate", "default.nix", "-A", ref.attr_path]).stdout.strip()
    shown = json.loads(run(["nix", "derivation", "show", "--recursive", drv_path]).stdout)
    # Newer Nix nests derivations under "derivations" and keys them by base name.
    derivations = shown.get("derivations", shown)
    # Newer Nix prints output hashes as SRI, older Nix as base16 beside hashAlgo.
    spellings = set(fakes) | {_sri_to_base16(fake) for fake in fakes}
    targets = []
    for name, derivation in derivations.items():
        hashes = {
            output.get("hash")
            for output in (derivation.get("outputs") or {}).values()
            if isinstance(output, dict)
        }
        if hashes & spellings:
            targets.append(name if name.startswith("/") else f"/nix/store/{name}")
    return sorted(targets)


def _sri_to_base16(sri: str) -> str:
    return base64.b64decode(sri.split("-", 1)[1]).hex()
