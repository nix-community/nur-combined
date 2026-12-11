#!/usr/bin/env bash
# Prepare a fresh Linux x86-64 directory. Timings run separately and offline.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
repo=$(git -C "$here" rev-parse --show-toplevel)
work=${1:?pass an empty working directory}
mkdir -p "$work"
cd "$work"
mkdir corpus oracle latest
git -C "$repo" archive v0.22.3 bench/corpus | tar -x --strip-components=2 -C corpus
sasso=sasso-x86_64-unknown-linux-gnu.tar.xz
pinned=dart-sass-1.104.1-linux-x64.tar.gz
current=dart-sass-1.109.0-linux-x64.tar.gz
curl -fsSLO "https://github.com/momiji-rs/sasso/releases/download/v0.22.3/$sasso"
curl -fsSLO "https://github.com/sass/dart-sass/releases/download/1.104.1/$pinned"
curl -fsSLO "https://github.com/sass/dart-sass/releases/download/1.109.0/$current"
sha256sum -c <<'SUM'
3bac67bf5e2a0937de59b57296847be6719fc65b41e6d8919753631113923d96  sasso-x86_64-unknown-linux-gnu.tar.xz
85f31863aa62a1ba93158105609b94206fe9e17a37ad2855a69c543f83d1abae  dart-sass-1.104.1-linux-x64.tar.gz
0dfa237edc701f59aaaf2799a649ae7cf8f216b05b15fd52dc980fd2ab2910e8  dart-sass-1.109.0-linux-x64.tar.gz
SUM
tar xf "$sasso"
tar xf "$pinned"
tar xf "$current" -C latest
cargo install --locked grass --version 0.13.4 --root grass-install -j2
cp -R "$here/grass-harness" .
(cd grass-harness && cargo build --locked --release)
echo '{"private":true}' > oracle/package.json
(cd oracle && npm install --save-exact --ignore-scripts --no-fund --no-audit sass@1.104.1)
