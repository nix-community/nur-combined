"""Read-only drift report. AUR recipes and remote patch bodies are data only."""

from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha256
import json
import os
from pathlib import Path
import re
import subprocess
import time
from urllib.error import HTTPError
from urllib.parse import quote
from urllib.request import Request, urlopen

from .engine import Absorbed, repair
from .inputs import CC, DSH, IDE, ROOT, RULES, TRAY, patch_path, run, source
from .syntax import require

META = {
    TRAY: ("Cargo.lock", "Cargo.toml"), DSH: ("Makefile",),
    CC: ("src-tauri/Cargo.lock", "package.json", "pnpm-lock.yaml"),
    IDE: ("PKGBUILD",),
}


def digest(text):
    return sha256(text.encode()).hexdigest()


def read_url(url, optional):
    request = Request(url, headers={"User-Agent": "nur-packages patch audit"})
    try:
        with urlopen(request, timeout=25) as response:
            body = response.read(5_000_001)
            require(len(body) <= 5_000_000, "oversized source")
            return body.decode()
    except HTTPError as exc:
        if optional and exc.code == 404:
            return None
        raise


def fetch(url, optional=False):
    for attempt in range(3):
        try:
            return read_url(url, optional)
        except OSError as exc:
            if attempt == 2 or getattr(exc, "code", None) in (403, 404):
                raise
            time.sleep(2**attempt)


def aur_metadata(info, script, local):
    fields = defaultdict(list)
    for line in info.splitlines():
        if " = " in line:
            k, v = line.strip().split(" = ", 1)
            fields[k].append(v)
    require(fields["pkgbase"] and fields["pkgver"] and "pkgname" in script,
            "invalid AUR response")
    patches = {}
    for key, items in list(fields.items()):
        if key != "source" and not key.startswith("source_"):
            continue
        arch = key[len("source"):]
        for i, url in enumerate(items):
            name = url.split("::")[0].split("?")[0].rsplit("/", 1)[-1]
            if not name.endswith((".patch", ".diff", ".patch.gz", ".diff.gz")):
                continue
            sums = [values[i] for k, values in sorted(fields.items())
                    if k.endswith("sums" + arch) and len(values) > i]
            data = ""
            if re.fullmatch(r"[\w.-]+\.(patch|diff)", url):
                data = local(url)
            patches[f"{name}{arch}"] = digest(json.dumps([url, sums, data]))
    return {
        "version": fields["pkgver"] + fields["pkgrel"],
        "dependencies": {k: v for k, v in fields.items() if "depends" in k},
        "recipe": digest(script), "sources": digest(info), "patches": patches,
    }


def aur(pkg):
    base = "https://aur.archlinux.org/cgit/aur.git/plain/"
    read = lambda name: fetch(base + quote(name) + "?h=" + RULES[pkg].aur)
    return aur_metadata(read(".SRCINFO"), read("PKGBUILD"), read)


def delta(old, new):
    return {"added": sorted(new.keys() - old.keys()),
            "removed": sorted(old.keys() - new.keys()),
            "modified": sorted(k for k in old.keys() & new.keys() if old[k] != new[k])}


def nixpkgs(pkg):
    input = json.loads((ROOT / "flake.lock").read_text())["nodes"]["nixpkgs"]
    result = {}
    for label, rev in (("pinned", input["locked"]["rev"]), ("channel", input["original"]["ref"])):
        url = f"https://raw.githubusercontent.com/NixOS/nixpkgs/{rev}/pkgs/by-name/{pkg[:2]}/{pkg}/package.nix"
        body = fetch(url, optional=True)
        result[label] = digest(body) if body else "absent from by-name"
    return result


def tip(pkg):
    repo = "https://github.com/" + RULES[pkg].repo + ".git"
    if pkg in (TRAY, IDE):
        ref = run("git", "ls-remote", repo, "HEAD", timeout=40).split()[0]
    else:
        refs = run("git", "ls-remote", "--tags", "--refs", repo, "v*", timeout=40)
        tags = [tag for tag in re.findall(r"refs/tags/(v\d+\.\d+\.\d+)$", refs, re.M)]
        require(tags, "no release tag")
        ref = max(tags, key=lambda t: tuple(map(int, t[1:].split("."))))
    require(re.fullmatch(r"[0-9a-f]{40}|v\d+\.\d+\.\d+", ref), "invalid revision")
    return ref


def github(pkg, directory):
    ref = tip(pkg)
    url = f"https://raw.githubusercontent.com/{RULES[pkg].repo}/{ref}/"
    paths = RULES[pkg].paths
    with ThreadPoolExecutor(max_workers=4) as pool:
        data = dict(zip(paths, pool.map(lambda p: fetch(url+p), paths)))
    result = {"revision": ref, "structure": {p: digest(s) for p, s in data.items()}}
    for name in META[pkg]:
        body = data.get(name) or fetch(url+name, optional=True)
        result[name] = digest(body) if body is not None else "absent"
    if pkg == IDE:
        data["PKGBUILD"] = data["PKGBUILD"].replace("7z x -y", "7zz x -y")
    logs = []
    try:
        old = source(pkg, ROOT)
        patch = (ROOT/patch_path(pkg)).read_text()
        label, diff = repair(pkg, old, data, patch, lambda *_: None, log=logs.append)
        if patch != diff:
            (directory / (pkg + ".review.patch")).write_text(diff)
        result["analysis"] = f"source checks only ({label})"
    except Absorbed:
        result["analysis"] = "upstream adoption, review removal"
    except ValueError as err:
        result["analysis"] = "quarantined: " + str(err)
    for message in logs:
        print(pkg, message.replace("\n", " ")[:240])
    (directory / (pkg + ".analysis.txt")).write_text("\n".join(logs))
    return result


def main():
    folder = Path(os.environ["RUNNER_TEMP"]) / "patch-report"
    folder.mkdir(exist_ok=True)
    state = folder / "sources.json"
    previous = json.loads(state.read_text()) if state.is_file() else {}
    current = previous.copy()
    report = ["## Patch sources", "", "Read-only comparison. Candidate patches require a build.", ""]
    missing = []
    for pkg, rule in RULES.items():
        report.append(f"### {pkg} · {rule.contract}")
        for kind, read in (("AUR", aur), ("Nixpkgs", nixpkgs),
                           ("GitHub", lambda name: github(name, folder))):
            key = f"{pkg}/{kind}"
            try:
                now = read(pkg)
                before = previous.get(key)
                current[key] = now
                changed = delta(before, now) if before else "baseline"
                report.append(f"- {kind} · {changed}")
                if kind == "AUR" and before:
                    report.append(f"  - Patches · {delta(before['patches'], now['patches'])}")
                elif kind == "GitHub":
                    report.append(f"  - {now['revision']} · {now['analysis']}")
                elif kind == "Nixpkgs" and now["pinned"] != now["channel"]:
                    report.append("  - Channel expression differs from the flake lock.")
            except (ValueError, OSError, subprocess.SubprocessError, IndexError) as exc:
                report.append(f"- {kind} unavailable · {type(exc).__name__}, retained prior data")
                print(f"::warning::{key} unavailable ({type(exc).__name__} "
                      f"{getattr(exc, 'code', '')})")
                missing.append(key)
    state.write_text(json.dumps(current, indent=2, sort_keys=True) + "\n")
    with open(os.environ["GITHUB_STEP_SUMMARY"], "a") as output:
        print("\n".join(report), file=output)
    print("\n".join(report))
    if len(missing) == len(RULES) * 3:
        raise SystemExit("No source could be inspected")


if __name__ == "__main__":
    main()
