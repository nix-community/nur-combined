#!/bin/sh
# Install the runtime from the upstream build and its matching vendored mathcat crate.
set -eu
library=$1
crate=$2
libdir=$3
datadir=$4
install -Dm755 "$library" "$libdir/libmathcat_c.so.0.7.2"
install -Dm644 LICENSE "$datadir/licenses/mathcat-for-c/LICENSE"
install -Dm644 "$crate/LICENSE" "$datadir/licenses/mathcat-for-c/LICENSE.MathCAT"
mkdir -p "$datadir/mathcat"
cp -R "$crate/Rules" "$datadir/mathcat/"
chmod -R u+w "$datadir/mathcat/Rules"
rm -rf "$datadir/mathcat/Rules/Languages/zz"
test -s "$datadir/mathcat/Rules/Languages/en/SimpleSpeak_Rules.yaml"
