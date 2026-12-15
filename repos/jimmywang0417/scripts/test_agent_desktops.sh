#!/usr/bin/env bash
# Run from the repository, or pass the three already-built output paths in order.
set -euo pipefail

if [[ $# == 0 ]]; then
  hub=$(nix build --no-link --print-out-paths .#codexhub)
  gtk=$(nix build --no-link --print-out-paths .#dsh-gtk)
  eac=$(nix build --no-link --print-out-paths .#deepseek-harness-eac)
elif [[ $# == 3 ]]; then
  hub=$1 gtk=$2 eac=$3
else
  echo "usage: $0 [CODEXHUB_OUT DSH_GTK_OUT EAC_OUT]" >&2
  exit 2
fi

check_desktop() {
  local out=$1 command=$2 icon=$3 size=$4
  local file="$out/share/applications/$command.desktop"
  test -x "$out/bin/$command"
  grep -Fx "Exec=$command" "$file"
  grep -Fx "Icon=$icon" "$file"
  test -s "$out/share/icons/hicolor/${size}x${size}/apps/$icon.png"
  if command -v desktop-file-validate >/dev/null; then
    desktop-file-validate "$file"
  fi
}

check_desktop "$hub" codexhub codexhub 256
check_desktop "$gtk" dsh-gtk dsh-gtk 192
check_desktop "$eac" deepseek-harness-eac dsh-eac-shell 900
test -s "$gtk/share/dsh-gtk/dsh-tray.png"

work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
mkdir -m700 "$work"/{home,config,cache,data,state,run,tmp}
isolated() {
  env -i PATH="$PATH" HOME="$work/home" TMPDIR="$work/tmp" \
    XDG_CONFIG_HOME="$work/config" XDG_CACHE_HOME="$work/cache" \
    XDG_DATA_HOME="$work/data" XDG_STATE_HOME="$work/state" \
    XDG_RUNTIME_DIR="$work/run" DSH_HOME="$work/home/.dsh" \
    timeout 30 "$@"
}

# The CLI parses --help before loading account settings. Never start an IM bridge.
isolated "$hub/bin/codexhub" --help | grep -F 'codexhub [--config PATH] gui'
isolated "$gtk/bin/dsh-gtk" --version | grep -E '^dsh-gtk [0-9]'
isolated "$gtk/bin/dsh-gtk" --help | grep -F -- '--toggle'

# Exercise the Nix-provided runtime and the rebuilt addons without starting DSH.
(
  cd "$eac/lib/deepseek-harness-eac/dsh-desktop"
  test -L vendor/node/node
  test -L vendor/npm
  test -L node_modules/@vscode/ripgrep-linux-x64/bin/rg
  isolated vendor/node/node --expose-internals --force-node-api-uncaught-exceptions-policy=true - <<'JS'
const assert = require("node:assert/strict");
const fs = require("node:fs");
const manifest = require("./bundle-manifest.json");
const integrity = require("./bundle-integrity.js");
assert.deepEqual(integrity.buildBundleManifest("node_modules"), manifest);
const result = integrity.verifyBundle("node_modules", manifest);
assert(result.ok && !result.skipped);
const { ModuleLoader } = require("@deepseek-ai/cordis-plugin-loader");
assert.equal(typeof ModuleLoader.fromInternal()?.import, "function");
const sharp = require("sharp");
const vips = fs.realpathSync(require.resolve("@img/sharp-libvips-linux-x64/binary"));
assert.match(vips, /-vips-[^/]+\/lib\/libvips-cpp\.so/);
sharp({create: {width: 2, height: 2, channels: 3, background: "red"}})
  .png().toBuffer().then(buf => assert.equal(buf.toString("ascii", 1, 4), "PNG"));
for (const name of ["koffi", "./native/supervisor/index.node", "./native/snapshot/index.node"]) {
  require(name);
}
const pty = require("node-pty").spawn(process.execPath, ["-e", "process.stdout.write(String(6 * 7))"], {
  cwd: process.env.HOME, env: process.env
});
let output = "";
process.exitCode = 1;
pty.onData(data => output += data);
pty.onExit(({exitCode}) => {
  assert.equal(exitCode, 0);
  assert.equal(output, "42");
  process.exitCode = 0;
  console.log(`EAC ${process.version}, ${Object.keys(manifest.packages).length} entries, sharp and node-pty OK`);
});
JS
)
# This is upstream's private stdio test, without the GUI or a DSH web listener.
isolated "$eac/bin/deepseek-harness-eac" --bridge-test | grep -F '4/4 checks passed'
