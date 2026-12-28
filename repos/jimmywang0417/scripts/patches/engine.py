"""Generate independent patch candidates, validate each, and keep a single safe outcome."""

from concurrent.futures import ThreadPoolExecutor
from difflib import unified_diff
from hashlib import sha256
from pathlib import Path
import re
import subprocess
from tempfile import TemporaryDirectory

from .contracts import observe
from .inputs import CC, DSH, IDE, RULES, TRAY, patch_path, run
from .intent import GUARD, POSIX_GUARD, dsh, regenerate
from .syntax import Refuse, port, require


def apply(files, diff, relax=False):
    require(0 < len(diff) < 512_000, "empty or oversized patch")
    require(not re.search(r"^(?:rename |copy |new file |deleted file |old mode |new mode |"
                          r"GIT binary patch|Binary files )", diff, re.M), "unsupported metadata")
    for sign, prefix in (("---", "a/"), ("+++", "b/")):
        paths = re.findall(r"^" + re.escape(sign) + " (.*)$", diff, re.M)
        require(sorted(paths) == sorted(prefix + p for p in files), "unexpected patch paths")
    with TemporaryDirectory() as tmp:
        root = Path(tmp)
        for p, data in files.items():
            require((root/p).resolve().is_relative_to(root), "unsafe source path")
            (root/p).parent.mkdir(exist_ok=True, parents=True)
            (root/p).write_text(data)
        args = ["git", "apply", "--whitespace=nowarn"]
        if relax:
            # Even a full-context hunk touching line 1 can move after a
            # header is added. Keep the supplied context and verify the
            # regenerated patch with strict git apply before returning it.
            args.extend(["--ignore-space-change", "--unidiff-zero"])
        r = subprocess.run(args, input=diff, text=True, cwd=root, capture_output=True, timeout=15)
        require(r.returncode == 0, r.stderr[:180] or "patch did not apply")
        require({str(p.relative_to(root)) for p in root.rglob("*") if not p.is_dir()}
                == set(files) and not any(p.is_symlink() for p in root.rglob("*")), "unsafe output")
        return {p: (root/p).read_text() for p in files}


def refresh(before, after):
    require(before.keys() == after.keys(), "partial repair")
    lines = []
    for p, s in before.items():
        require(s.endswith("\n") and after[p].endswith("\n"), "missing final newline")
        lines.extend(unified_diff(s.splitlines(True), after[p].splitlines(True),
                                  "a/" + p, "b/" + p, n=2))
    return "".join("\n" if line == " \n" else line for line in lines)


def merge(old, applied, new):
    result = {}
    with TemporaryDirectory() as d:
        for p in old:
            for label, tree in (("target", new), ("base", old), ("local", applied)):
                Path(d, label).write_text(tree[p])
            result[p] = run("git", "merge-file", "-p", "target", "base", "local", cwd=d,
                            timeout=10, stderr=subprocess.DEVNULL)
    return result


def previous(pkg):
    """Use previous accepted patch blobs from the first-parent history only."""
    path = str(patch_path(pkg))
    hashes = run("git", "log", "--first-parent", "-6", "--format=%H", "--", path)
    for rev in hashes.splitlines()[1:]:
        try:
            yield rev[:9], run("git", "show", rev + ":" + path, stderr=subprocess.DEVNULL)
        except subprocess.CalledProcessError:
            continue


def payload(diff):
    return [line for line in diff.splitlines() if line.startswith(("+", "-"))
            and not line.startswith(("+++", "---"))]


def protect(pkg, old, patched, new, result):
    require(set(result) == set(RULES[pkg].paths), "wrong source set")
    if pkg in (TRAY, DSH):
        # A clean merge may still put a guard after token access or touch a
        # different test. Independently reconstruct the allowed edits.
        expected = regenerate(pkg, old, patched, new)
        require(result == expected or (pkg == DSH and result == dsh(new, POSIX_GUARD)),
                "unexpected change outside policy")
    elif pkg in (CC, IDE):
        for path in old:
            def changes(a, b):
                return payload(refresh({path: a}, {path: b}))
            require(changes(old[path], patched[path]) == changes(new[path], result[path]),
                    "unreviewed payload in " + path)


def select(candidates, validate, log, *, equivalent=lambda files: files):
    def check(item):
        source, diff, files = item
        try:
            validate(diff, files)
            return item
        except (ValueError, OSError, subprocess.SubprocessError) as err:
            log(f"{source} rejected in build: {err}")
            return None
    with ThreadPoolExecutor(max_workers=2) as pool:
        passed = [item for item in pool.map(check, candidates) if item]
    require(passed, "no candidate passed all checks")
    reference = equivalent(passed[0][2])
    require(all(equivalent(files) == reference for _, _, files in passed),
            "conflicting validated repairs")
    return passed[0][:2]


class Absorbed(Refuse):
    pass


def repair(pkg, old, new, patch, validate, history=(), log=print):
    require(set(old) == set(new) == set(RULES[pkg].paths), "invalid inputs")
    patched = apply(old, patch)
    baseline = observe(pkg, patched)
    try:
        upstream = observe(pkg, new)
    except ValueError:
        pass
    else:
        if upstream == baseline:
            raise Absorbed("upstream already satisfies contract, review patch retirement")
    def structural(symbols):
        return {p: port(p, old[p], patched[p], new[p], symbols) for p in old}
    attempts = [
        ("context", lambda: apply(new, patch, relax=True)),
        *(("history " + key, lambda diff=diff: apply(new, diff, relax=True))
          for key, diff in history),
        ("three-way", lambda: merge(old, patched, new)),
        ("AST", lambda: structural(False)),
        ("symbols", lambda: structural(True)),
        ("intent", lambda: regenerate(pkg, old, patched, new)),
    ]
    if pkg == DSH and "#include <string.h>" in new["dsh-gtk.c"]:
        attempts.append(("POSIX token guard", lambda: dsh(new, POSIX_GUARD)))
    candidates = {}
    for label, generate in attempts:
        try:
            files = generate()
            digest = sha256("\0".join(files[p] for p in sorted(files)).encode()).hexdigest()
            if digest in candidates:
                log(f"{label} agrees with {candidates[digest][0]} ({digest[:12]})")
                continue
            protect(pkg, old, patched, new, files)
            require(observe(pkg, files) == baseline, "changed behavior")
            try:
                reuse = apply(new, patch) == files
            except Refuse:
                reuse = False
            diff = patch if reuse else refresh(new, files)
            require(apply(new, diff) == files, "patch round trip failed")
            candidates[digest] = label, diff, files
            log(f"{label} ready for isolated validation ({digest[:12]})")
        except (ValueError, subprocess.SubprocessError) as err:
            reason = " ".join(str(err).splitlines())[:300]
            log(f"{label} refused: {reason}")
    def equivalent(files):
        # Only the two reviewed, executable allow-list guards are interchangeable.
        if pkg == DSH:
            return files["dsh-gtk.c"].replace(POSIX_GUARD, GUARD)
        return files
    return select(list(candidates.values()), validate, log, equivalent=equivalent)
