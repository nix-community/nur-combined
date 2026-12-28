"""Resolve the two independent fixed-output derivations of the reviewed Tauri recipe."""

from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import re
import subprocess
from tempfile import TemporaryDirectory

ZERO = "sha256-" + "A"*43 + "="
HASH = r"sha256-[A-Za-z0-9+/]{43}="


def replace_pins(content, version, source, cargo, pnpm):
    for value in source, cargo, pnpm:
        if not re.fullmatch(HASH, value):
            raise ValueError("invalid fixed-output hash")
    if not re.fullmatch(r"\d+[.]\d+[.]\d+", version):
        raise ValueError("unexpected CC Switch version")
    pins = iter([source, cargo, pnpm])
    pattern = rf'(?m)^(\s*(?:hash|cargoHash) = ")({HASH})(";)$'
    matches = re.findall(pattern, content)
    if [left.split()[0] for left, *_ in matches] != ["hash", "cargoHash", "hash"]:
        raise ValueError("CC Switch pin layout changed")
    content = re.sub(pattern, lambda m: m[1]+next(pins)+m[3], content)
    content, count = re.subn(r'(?m)^  version = "[^"]+";$', f'  version = "{version}";', content)
    if count != 1:
        raise ValueError("CC Switch version layout changed")
    return content


def fixed_output(root, attr):
    target = ".#cc-switch." + attr
    drv = subprocess.check_output(["nix", "eval", "--raw", target + ".drvPath"],
                                  text=True, cwd=root, timeout=90)
    if attr == "cargoDeps" and drv.endswith("-vendor.drv"):
        # fetchCargoVendor hashes its staging input, then normalizes it.
        inputs = subprocess.check_output(["nix-store", "--query", "--references", drv],
                                         cwd=root, text=True, timeout=60).splitlines()
        [drv] = [ref for ref in inputs if ref.endswith("-vendor-staging.drv")]
    r = subprocess.run(["nix", "build", "--no-link", "--no-write-lock-file", target],
                       cwd=root, text=True, capture_output=True, timeout=900)
    # Accept a hash only from this exact derivation, then require a clean
    # rebuild with that hash before the normal package tests can begin.
    matches = re.findall(r"hash mismatch in fixed-output derivation ['‘]" + re.escape(drv)
                         + r"['’]:\s+specified:\s+" + re.escape(ZERO)
                         + r"\s+got:\s+(" + HASH + ")", r.stderr)
    if r.returncode == 0 or len(matches) != 1:
        print(r.stderr[-1300:])
        raise ValueError("cannot verify " + attr)
    return matches[0]


def pin(root, item, version, source):
    path = root / item["file"]
    old = path.read_text()
    with TemporaryDirectory() as temp:
        work = Path(temp)
        subprocess.run(["git", "checkout-index", "--all", "--prefix="+temp+"/"],
                       cwd=root, check=True)
        recipe = work / item["file"]
        recipe.write_text(replace_pins(old, version, source, ZERO, ZERO))
        with ThreadPoolExecutor(max_workers=2) as pool:
            cargo, pnpm = pool.map(lambda key: fixed_output(work, key), ("cargoDeps", "pnpmDeps"))
        proposed = replace_pins(old, version, source, cargo, pnpm)
        recipe.write_text(proposed)
        subprocess.run(["nix", "build", "--no-link", "--no-write-lock-file",
                        ".#cc-switch.cargoDeps", ".#cc-switch.pnpmDeps"], cwd=work,
                       check=True, timeout=900)
    path.write_text(proposed)
