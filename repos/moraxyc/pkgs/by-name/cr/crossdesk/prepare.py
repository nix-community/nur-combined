#!/usr/bin/env python3
"""Export the dependency pins of this CrossDesk source release."""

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

slint = pin(options, r'add_requires\("slint ([0-9.]+)"')
httplib = pin(options, r'add_requires\("cpp-httplib v([0-9.]+)"')
tinyfiledialogs = pin(options, r'add_requires\("tinyfiledialogs ([0-9.]+)"')
svt_av1 = pin(minirtc, r'"svt-av1 v([0-9.]+)"')
concurrentqueue = pin(minirtc, r'"concurrentqueue ([0-9.]+)"')
tinyfiledialogs_commit = tinyfiledialogs_rev(tinyfiledialogs)

pins = {
    "concurrentqueue": {
        "version": concurrentqueue,
        "hash": prefetch(f"github:cameron314/concurrentqueue/v{concurrentqueue}"),
    },
    "httplib": {
        "version": httplib,
        "hash": prefetch(f"github:yhirose/cpp-httplib/v{httplib}"),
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
}
(root / "deps.json").write_text(json.dumps(pins, indent=2) + "\n")
