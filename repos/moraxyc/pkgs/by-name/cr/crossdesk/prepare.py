#!/usr/bin/env python3
"""Export the dependency pins of this CrossDesk source release."""

import base64
import json
import os
from pathlib import Path
import re
import subprocess
import urllib.request

root = Path(os.environ["FETCHRIX_SOURCE"])
TINYFILEDIALOGS_RECIPE = "https://raw.githubusercontent.com/xmake-io/xmake-repo/master/packages/t/tinyfiledialogs/xmake.lua"


def pin(path, pattern):
    versions = set(re.findall(pattern, (root / path).read_text()))
    if len(versions) != 1:
        raise ValueError(f"Expected exactly one version for {pattern} in {path}, found {sorted(versions)}")
    return versions.pop()


def prefetch(flake_ref):
    result = subprocess.run(
        ["nix", "flake", "prefetch", "--json", flake_ref],
        check=True,
        capture_output=True,
        text=True,
    )
    return json.loads(result.stdout)["hash"]


def tinyfiledialogs_rev(version):
    with urllib.request.urlopen(TINYFILEDIALOGS_RECIPE) as response:
        recipe = response.read().decode()
    revs = re.findall(rf'add_versions\("{re.escape(version)}", "([0-9a-f]{{40}})"\)', recipe)
    if len(revs) != 1:
        raise ValueError(f"Expected exactly one xmake-repo commit for tinyfiledialogs {version}")
    return revs[0]


options = "apps/desktop/xmake/options.lua"
minirtc = "deps/submodules/minirtc/xmake.lua"
slint_xmake = "deps/thirdparty/slint/xmake.lua"

slint = pin(options, r'add_requires\("slint ([0-9.]+)"')
# Newer CrossDesk sources use libcurl instead. Still require a valid pin
# whenever the desktop build declares or links cpp-httplib.
desktop_xmake = (options, "apps/desktop/xmake/targets.lua")
uses_httplib = any(
    re.search(r"\b(?:cpp-httplib|httplib_version)\b", (root / path).read_text())
    for path in desktop_xmake
)
httplib = pin(options, r'httplib_version\s*=.*\bor\s+"v([0-9.]+)"') if uses_httplib else None
tinyfiledialogs = pin(options, r'add_requires\("tinyfiledialogs ([0-9.]+)"')
svt_av1 = pin(minirtc, r'"svt-av1 v([0-9.]+)"')
concurrentqueue = pin(minirtc, r'"concurrentqueue ([0-9.]+)"')
tinyfiledialogs_commit = tinyfiledialogs_rev(tinyfiledialogs)

winit_matches = set(
    re.findall(
        rf'add_resources\("{re.escape(slint)}",\s*"winit",\s*"[^"]*winit-([0-9.]+)\.crate[^"]*",\s*"([0-9a-f]{{64}})"\)',
        (root / slint_xmake).read_text(),
    )
)
if len(winit_matches) != 1:
    raise ValueError(
        f"Expected exactly one winit resource for slint {slint} in {slint_xmake}, found {sorted(winit_matches)}"
    )
winit, winit_sha256 = winit_matches.pop()
winit_hash = "sha256-" + base64.b64encode(bytes.fromhex(winit_sha256)).decode()

pins = {
    "concurrentqueue": {
        "version": concurrentqueue,
        "hash": prefetch(f"github:cameron314/concurrentqueue/v{concurrentqueue}"),
    },
    "slint": {
        "version": slint,
        "hash": prefetch(f"github:slint-ui/slint/v{slint}"),
    },
    "svt-av1": {
        "version": svt_av1,
        "hash": prefetch(f"gitlab:AOMediaCodec/SVT-AV1/v{svt_av1}"),
    },
    "tinyfiledialogs": {
        "version": tinyfiledialogs,
        "rev": tinyfiledialogs_commit,
        "hash": prefetch(f"git+https://git.code.sf.net/p/tinyfiledialogs/code?rev={tinyfiledialogs_commit}"),
    },
    "winit": {
        "version": winit,
        "hash": winit_hash,
    },
}
if httplib is not None:
    pins["httplib"] = {
        "version": httplib,
        "hash": prefetch(f"github:yhirose/cpp-httplib/v{httplib}"),
    }
(root / "deps.json").write_text(json.dumps(dict(sorted(pins.items())), indent=2) + "\n")
