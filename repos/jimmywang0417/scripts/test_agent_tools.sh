#!/usr/bin/env bash
# Run at the repository root. Requires Python 3 and unprivileged Linux namespaces.
# --with-herdr also checks Corral and Thyra without starting a Herdr server.
set -euo pipefail
packages=(autohand-cli stakpak vtcode)
case "$*" in
  "") ;;
  --with-herdr) packages+=(herdr-corral thyra) ;;
  *) echo "Usage: $0 [--with-herdr]" >&2; exit 2 ;;
esac

outputs=()
for package in "${packages[@]}"; do
  out=$(nix build --no-link --print-out-paths ".#$package")
  outputs+=("$out")
done

# Stakpak probes for upgrades even in ACP mode. Fail closed if unshare is unavailable.
unshare --user --map-root-user --net -- env -i USER=test PATH="$PATH" \
  timeout 60 python3 - "${outputs[@]}" <<'PY'
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

autohand, stakpak, vtcode, *herdr = map(Path, sys.argv[1:])


def initialize(name, cmd):
    request = {"jsonrpc": "2.0", "id": 1, "method": "initialize",
               "params": {"protocolVersion": 1, "clientCapabilities": {}}}
    with subprocess.Popen(cmd, stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True) as proc:
        try:
            proc.stdin.write(json.dumps(request) + "\n")
            proc.stdin.flush()
            reply = json.loads(proc.stdout.readline())
            result = reply["result"]
            info = result["agentInfo"]
            if reply["id"] != 1 or result["protocolVersion"] != 1 or info["name"] != name:
                raise RuntimeError(f"Unexpected ACP response: {reply}")
            print(name, info["version"], "ACP v1 OK")
        finally:
            proc.terminate()
            try:
                proc.wait(timeout=3)
            except subprocess.TimeoutExpired:
                proc.kill()


with tempfile.TemporaryDirectory() as tmp:
    os.environ.update(HOME=tmp, AUTOHAND_OFFLINE="1", AUTOHAND_SKIP_PING="1",
                      AUTOHAND_DISABLE_AUTO_REPORT="1")
    for key in ("CONFIG_HOME", "CACHE_HOME", "DATA_HOME", "RUNTIME_DIR", "STATE_HOME"):
        directory = Path(tmp, key)
        directory.mkdir(mode=0o700)
        os.environ["XDG_" + key] = str(directory)
    workspace = Path(tmp, "workspace")
    workspace.mkdir()
    os.chdir(workspace)
    initialize("autohand-cli", [autohand / "bin/autohand", "--acp"])
    initialize("stakpak", [stakpak / "bin/stakpak", "acp"])
    os.environ["VT_ACP_ENABLED"] = "1"
    initialize("vtcode", [vtcode / "bin/vtcode", "--provider", "ollama", "--model", "gpt-oss:20b", "acp"])
    if herdr:
        corral, thyra = herdr
        result = subprocess.check_output([corral / "bin/corral", "--launch-decision"],
                                         input="[]", text=True)
        if result.strip() != "OPEN":
            raise RuntimeError(f"Unexpected Corral launch decision: {result}")
        print("Corral launch decision OK")
        subprocess.run([thyra / "bin/thyra", "--version"], check=True)
PY
