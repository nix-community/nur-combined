#!/usr/bin/env bash
set -euo pipefail

# Arguments are the radare2, r2dec, r2ghidra and jscpd store paths, in order.
r2=$1/bin/radare2
jscpd=$4/bin/jscpd
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
cd "$tmp"
export HOME="$tmp" XDG_DATA_HOME="$tmp/data" XDG_CONFIG_HOME="$tmp/config" XDG_CACHE_HOME="$tmp/cache"
unset SLEIGHHOME R2_LIBR_PLUGINS

# Mirror the Home Manager layout and let radare2 discover both plugins.
plugins=$XDG_DATA_HOME/radare2/plugins
mkdir -p "$plugins"
ln -s "$2"/lib/radare2/*/libcore_pdd.so "$plugins/"
ln -s "$3"/lib/radare2/*/libcore_r2ghidra.so "$plugins/"
ln -s "$3"/lib/radare2/*/r2ghidra_sleigh "$plugins/"

printf 'int main(void) { return 42; }\n' | cc -O1 -x c -o sample -
"$r2" -q -e scr.color=0 -c pdgs sample > languages
grep '^x86:LE:32:' languages
grep '^x86:LE:64:' languages
for command in pdd pdg; do
    "$r2" -q -e scr.color=0 -c "s main; af; $command" sample > "$command.c"
    cat "$command.c"
    grep -qw return "$command.c"
    grep -Eq '(^|[^[:alnum:]_])(42|0x0*2[aA])([^[:alnum:]_]|$)' "$command.c"
done

"$jscpd" --version | grep -E '(^|[[:space:]])5\.4\.3$'
mkdir src
cat > src/first.js <<'JS'
function total(values) {
    let sum = 0;
    for (const value of values) {
        sum += value;
    }
    return sum;
}
JS
cp src/first.js src/second.js
"$jscpd" --min-lines 3 --min-tokens 10 --reporters json --output report src
jq -e 'any(.duplicates[]; ([.firstFile.name, .secondFile.name] |
    map(split("/") | last) | sort) == ["first.js", "second.js"])' report/jscpd-report.json
