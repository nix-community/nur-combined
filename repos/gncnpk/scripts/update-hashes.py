#!/usr/bin/env python3
"""Update release hashes in packaging files for a tagged iis-honeypot release.

Downloads the GitHub source tarball and zip for the tag, the Windows zip
release asset, and reads the PyPI sdist digest, then rewrites every in-repo
hash location it knows how to handle. Stdlib only.

Usage:
    python3 scripts/update-hashes.py 1.0.3 [--dry-run] [--root DIR]
                                     [--skip-windows] [--skip-pypi]

Exit code is 0 when every handled file is up to date or was updated,
1 when a download or a required pattern failed. Files that cannot be
updated automatically are listed at the end with the reason.
"""

import argparse
import base64
import difflib
import hashlib
import json
import re
import sys
import urllib.request
from pathlib import Path

REPO = "gncnpk/nemesiis-honeypot"
USER_AGENT = "iis-honeypot-update-hashes"


def fetch(url):
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(req, timeout=120) as resp:
        return resp.read()


def digests(data):
    out = {
        "sha256": hashlib.sha256(data).hexdigest(),
        "sha512": hashlib.sha512(data).hexdigest(),
        "blake2b": hashlib.blake2b(data).hexdigest(),
        "size": str(len(data)),
    }
    try:
        out["rmd160"] = hashlib.new("ripemd160", data).hexdigest()
    except (ValueError, TypeError):
        out["rmd160"] = None
    return out


def guix_base32(digest_bytes):
    """Nix/Guix base32 encoding of a sha256 digest."""
    alphabet = "0123456789abcdfghijklmnpqrsvwxyz"
    out_len = (len(digest_bytes) * 8 - 1) // 5 + 1
    chars = []
    for n in range(out_len - 1, -1, -1):
        b = n * 5
        i, j = b // 8, b % 8
        c = digest_bytes[i] >> j
        if i + 1 < len(digest_bytes):
            c |= digest_bytes[i + 1] << (8 - j)
        chars.append(alphabet[c & 0x1F])
    return "".join(chars)


class Updater:
    def __init__(self, root, version, dry_run):
        self.root = Path(root)
        self.version = version
        self.dry_run = dry_run
        self.changed = []
        self.unchanged = []
        self.manual = []
        self.errors = []

    def apply(self, relpath, transforms, create=False):
        """transforms: list of (pattern, replacement, label)."""
        path = self.root / relpath
        if not path.exists():
            if create:
                old = ""
            else:
                self.manual.append(f"{relpath}: not present, skipped")
                return
        else:
            old = path.read_text(encoding="utf-8")
        new = old
        for pattern, replacement, label in transforms:
            new2, count = re.subn(pattern, replacement, new)
            if count == 0:
                self.errors.append(f"{relpath}: pattern not found for {label}")
            new = new2
        if new == old:
            self.unchanged.append(relpath)
            return
        self.changed.append(relpath)
        if self.dry_run:
            diff = difflib.unified_diff(
                old.splitlines(keepends=True),
                new.splitlines(keepends=True),
                fromfile=f"a/{relpath}",
                tofile=f"b/{relpath}",
            )
            sys.stdout.writelines(diff)
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(new, encoding="utf-8")

    def write_new(self, relpath, content):
        path = self.root / relpath
        old = path.read_text(encoding="utf-8") if path.exists() else ""
        if old == content:
            self.unchanged.append(relpath)
            return
        self.changed.append(relpath)
        if self.dry_run:
            diff = difflib.unified_diff(
                old.splitlines(keepends=True),
                content.splitlines(keepends=True),
                fromfile=f"a/{relpath}",
                tofile=f"b/{relpath}",
            )
            sys.stdout.writelines(diff)
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(content, encoding="utf-8")


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("version", help="release version, with or without v prefix")
    ap.add_argument("--root", default=".", help="repository root (default: .)")
    ap.add_argument("--dry-run", action="store_true",
                    help="show diffs, write nothing")
    ap.add_argument("--skip-windows", action="store_true",
                    help="do not fetch the Windows zip release asset")
    ap.add_argument("--skip-pypi", action="store_true",
                    help="do not look up the PyPI sdist digest")
    args = ap.parse_args()

    version = args.version.lstrip("v")
    tag = f"v{version}"
    up = Updater(args.root, version, args.dry_run)

    print(f"Fetching {REPO} {tag} artifacts...")
    tarball = fetch(f"https://github.com/{REPO}/archive/refs/tags/{tag}.tar.gz")
    zipball = fetch(f"https://github.com/{REPO}/archive/refs/tags/{tag}.zip")
    tar = digests(tarball)
    zipd = digests(zipball)
    print(f"  tarball sha256 {tar['sha256']} size {tar['size']}")
    print(f"  zip     sha256 {zipd['sha256']} size {zipd['size']}")

    windows = None
    if not args.skip_windows:
        try:
            data = fetch(
                f"https://github.com/{REPO}/releases/download/{tag}/"
                "iis-honeypot-windows.zip")
            windows = digests(data)
            print(f"  windows sha256 {windows['sha256']} size {windows['size']}")
        except Exception as exc:  # asset may not be uploaded yet
            up.manual.append(
                f"winget/chocolatey: Windows zip asset not fetched ({exc}); "
                "rerun after the release asset is uploaded")

    pypi_sha256 = None
    if not args.skip_pypi:
        try:
            meta = json.loads(fetch(
                f"https://pypi.org/pypi/iis-honeypot/{version}/json"))
            for url in meta["urls"]:
                if url["filename"].endswith(".tar.gz"):
                    pypi_sha256 = url["digests"]["sha256"]
            if pypi_sha256:
                print(f"  pypi sdist sha256 {pypi_sha256}")
            else:
                up.manual.append("conda: no sdist found on PyPI for this version")
        except Exception as exc:
            up.manual.append(
                f"conda: PyPI lookup failed ({exc}); rerun after PyPI publish")

    ver = re.escape(version)
    any_ver = r"\d+\.\d+\.\d+"

    # Homebrew, both copies: url version + sha256 of tarball.
    for rel in ("Formula/iis-honeypot.rb", "packaging/homebrew/iis-honeypot.rb"):
        up.apply(rel, [
            (rf"(archive/refs/tags/v){any_ver}(\.tar\.gz)", rf"\g<1>{version}\g<2>", "url version"),
            (r'(sha256 ")[0-9a-f]{64}(")', rf"\g<1>{tar['sha256']}\g<2>", "sha256"),
        ])

    # Scoop bucket: version, url, extract_dir, hash of zip.
    up.apply("bucket/iis-honeypot.json", [
        (rf'("version": "){any_ver}(")', rf"\g<1>{version}\g<2>", "version"),
        (rf"(archive/refs/tags/v){any_ver}(\.zip)", rf"\g<1>{version}\g<2>", "url version"),
        (rf'("extract_dir": "nemesiis-honeypot-){any_ver}(")', rf"\g<1>{version}\g<2>", "extract_dir"),
        (r'("hash": ")[0-9a-f]{64}(")', rf"\g<1>{zipd['sha256']}\g<2>", "hash"),
    ])

    # Arch PKGBUILD.
    up.apply("packaging/arch/PKGBUILD", [
        (rf"(pkgver=){any_ver}", rf"\g<1>{version}", "pkgver"),
        (r"(sha256sums=\(')[0-9a-f]{64}('\))", rf"\g<1>{tar['sha256']}\g<2>", "sha256sums"),
    ])

    # Void template.
    up.apply("packaging/void/template", [
        (rf"(version=){any_ver}", rf"\g<1>{version}", "version"),
        (r"(checksum=)[0-9a-f]{64}", rf"\g<1>{tar['sha256']}", "checksum"),
    ])

    # MacPorts Portfile: version, rmd160, sha256, size.
    mac = [
        (rf"(github\.setup\s+gncnpk nemesiis-honeypot ){any_ver}", rf"\g<1>{version}", "version"),
        (r"(sha256\s+)[0-9a-f]{64}", rf"\g<1>{tar['sha256']}", "sha256"),
        (r"(size\s+)\d+", rf"\g<1>{tar['size']}", "size"),
    ]
    if tar["rmd160"]:
        mac.append((r"(rmd160\s+)[0-9a-f]{40}", rf"\g<1>{tar['rmd160']}", "rmd160"))
    else:
        up.manual.append("packaging/macports/Portfile: ripemd160 unavailable "
                         "in this Python/OpenSSL, update rmd160 manually")
    up.apply("packaging/macports/Portfile", mac)

    # Alpine APKBUILD: pkgver + sha512sums for tarball and local files.
    alpine = [(rf"(pkgver=){any_ver}", rf"\g<1>{version}", "pkgver"),
              (rf"[0-9a-f]{{128}}(  iis-honeypot-){any_ver}(\.tar\.gz)",
               rf"{tar['sha512']}\g<1>{version}\g<2>", "tarball sha512")]
    for local in ("iis-honeypot.initd", "iis-honeypot.confd"):
        local_path = up.root / "packaging/alpine" / local
        if local_path.exists():
            local_sha = hashlib.sha512(local_path.read_bytes()).hexdigest()
            alpine.append((rf"[0-9a-f]{{128}}(  {re.escape(local)})",
                           rf"{local_sha}\g<1>", f"{local} sha512"))
    up.apply("packaging/alpine/APKBUILD", alpine)

    # Guix: version + base32 sha256.
    base32 = guix_base32(bytes.fromhex(tar["sha256"]))
    up.apply("packaging/guix/iis-honeypot.scm", [
        (rf'(\(version "){any_ver}("\))', rf"\g<1>{version}\g<2>", "version"),
        (r'(\(base32 ")[0-9a-z]{52}("\))', rf"\g<1>{base32}\g<2>", "base32 sha256"),
    ])

    # NUR: version + SRI sha256 of the tarball.
    sri = "sha256-" + base64.b64encode(
        bytes.fromhex(tar["sha256"])).decode()
    up.apply("packaging/nur/iis-honeypot.nix", [
        (rf'(version = "){any_ver}(";)', rf"\g<1>{version}\g<2>", "version"),
        (r'(hash = ")sha256-[A-Za-z0-9+/=]{44}(";)',
         rf"\g<1>{sri}\g<2>", "SRI sha256"),
    ])

    # conda recipes: version + PyPI sdist sha256.
    if pypi_sha256:
        up.apply("packaging/conda/recipe.yaml", [
            (rf'(version: "){any_ver}(")', rf"\g<1>{version}\g<2>", "version"),
            (r"(sha256: )[0-9a-f]{64}", rf"\g<1>{pypi_sha256}", "sha256"),
        ])
        up.apply("packaging/conda/meta.yaml", [
            (rf'(set version = "){any_ver}(")', rf"\g<1>{version}\g<2>", "version"),
            (r"(sha256: )[0-9a-f]{64}", rf"\g<1>{pypi_sha256}", "sha256"),
        ])

    # winget + Chocolatey: Windows zip hash.
    if windows:
        up.apply("packaging/winget/gncnpk.iis-honeypot.installer.yaml", [
            (rf"(PackageVersion: ){any_ver}", rf"\g<1>{version}", "PackageVersion"),
            (rf"(releases/download/v){any_ver}(/iis-honeypot-windows\.zip)",
             rf"\g<1>{version}\g<2>", "InstallerUrl version"),
            (r"(InstallerSha256: )[0-9A-Fa-f]{64}",
             rf"\g<1>{windows['sha256'].upper()}", "InstallerSha256"),
        ])
        for rel in ("packaging/winget/gncnpk.iis-honeypot.yaml",
                    "packaging/winget/gncnpk.iis-honeypot.locale.en-US.yaml"):
            up.apply(rel, [
                (rf"(PackageVersion: ){any_ver}", rf"\g<1>{version}", "PackageVersion"),
            ])
        up.apply("packaging/chocolatey/tools/chocolateyinstall.ps1", [
            (rf"(releases/download/v){any_ver}(/iis-honeypot-windows\.zip)",
             rf"\g<1>{version}\g<2>", "url version"),
            (r"(\$checksum = ')[0-9a-f]{64}(')",
             rf"\g<1>{windows['sha256']}\g<2>", "checksum"),
        ])
        up.apply("packaging/chocolatey/iis-honeypot.nuspec", [
            (rf"(<version>){any_ver}(</version>)", rf"\g<1>{version}\g<2>", "version"),
        ])

    # FreeBSD distinfo: generated file, create or refresh.
    if (up.root / "packaging/freebsd/Makefile").exists():
        up.write_new(
            "packaging/freebsd/distinfo",
            f"TIMESTAMP = 0\n"
            f"SHA256 (nemesiis-honeypot-{version}.tar.gz) = {tar['sha256']}\n"
            f"SIZE (nemesiis-honeypot-{version}.tar.gz) = {tar['size']}\n")
        up.manual.append(
            "packaging/freebsd/distinfo: TIMESTAMP left as 0, set it to the "
            "tarball fetch time when submitting the port update")

    # Gentoo: ebuild is version-named and Manifest is generated by
    # pkgdev/ebuild tooling, so only report what is needed.
    gentoo_dir = up.root / "packaging/gentoo"
    if gentoo_dir.exists():
        ebuild = gentoo_dir / f"iis-honeypot-{version}.ebuild"
        if not ebuild.exists():
            up.manual.append(
                f"packaging/gentoo: no iis-honeypot-{version}.ebuild yet; "
                "copy the previous ebuild, then regenerate Manifest with "
                f"pkgdev manifest (DIST iis-honeypot-{version}.tar.gz "
                f"{tar['size']} BLAKE2B {tar['blake2b']} "
                f"SHA512 {tar['sha512']})")
        elif not (gentoo_dir / "Manifest").exists():
            up.manual.append(
                "packaging/gentoo: ebuild present but no Manifest; "
                "generate it with pkgdev manifest")

    # Known locations with no in-repo hash to rotate.
    up.manual.append("flake.nix: src is the local tree, no hash to update")
    up.manual.append("nixpkgs pkgs/by-name/ii/iis-honeypot: external repo, "
                     f"update version and hash there (tarball sha256 {tar['sha256']}, "
                     f"SRI {sri})")
    up.manual.append("packaging/fedora/iis-honeypot.spec: version and changelog "
                     "are manual, no hash in spec")

    print()
    verb = "would change" if args.dry_run else "changed"
    print(f"{verb}: {len(up.changed)} file(s)")
    for rel in up.changed:
        print(f"  {rel}")
    print(f"already up to date: {len(up.unchanged)} file(s)")
    for rel in up.unchanged:
        print(f"  {rel}")
    if up.manual:
        print("manual / not automated:")
        for note in up.manual:
            print(f"  - {note}")
    if up.errors:
        print("errors:")
        for err in up.errors:
            print(f"  - {err}")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
