#!/usr/bin/env bash
# Check whether Apple has replaced any of the images in sources.json, and update that file if so.
# Without changes, this only sends a HEAD request for each image.
#
# Needs bash, curl, jq, GNU date and nix.
set -euo pipefail

dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(cd "$dir/../.." && pwd)"
sources="$dir/sources.json"
base_url=https://devimages-cdn.apple.com/design/resources/download

tmp="$(mktemp -d)"
cp "$sources" "$tmp/original.json"
cp "$sources" "$tmp/new.json"
cleanup() {
    # If anything failed, leave sources.json as it was.
    if [ "$1" -ne 0 ]; then cat "$tmp/original.json" > "$sources"; fi
    rm -rf "$tmp"
}
trap 'cleanup $?' EXIT

fetch() { curl -fsSL --retry 3 --retry-all-errors --connect-timeout 20 "$@"; }

# Print a header from a file of response headers. With redirects, the last response counts.
header() {
    tr -d '\r' < "$2" | awk -v name="$1:" \
        'tolower($1) == name { sub(/^[^ ]+ +/, ""); value = $0 } END { print value }'
}

# Set etag and modified from a file of response headers.
read_headers() {
    local date
    etag="$(header etag "$1")"
    date="$(header last-modified "$1")"
    if [ -z "$etag" ] || [ -z "$date" ]; then
        echo "error: $name.dmg came without an ETag or Last-Modified header" >&2
        exit 1
    fi
    modified="$(date -u -d "$date" +%Y-%m-%dT%H:%M:%SZ)"
}

version="$(jq -r .version "$sources")"
fonts_changed=

for name in $(jq -r '.images | keys[]' "$sources"); do
    old() { jq -r --arg name "$name" ".images[\$name].$1" "$sources"; }

    fetch -I -o /dev/null -D "$tmp/headers" "$base_url/$name.dmg"
    read_headers "$tmp/headers"
    if [ "$etag" = "$(old etag)" ]; then
        echo "$name: unchanged"
        continue
    fi

    # Take the headers again from the download itself, in case another CDN server answers it.
    echo "$name: new ETag, downloading"
    fetch -o "$tmp/$name.dmg" -D "$tmp/headers" "$base_url/$name.dmg"
    read_headers "$tmp/headers"
    if [[ "$modified" < "$(old lastModified)" ]]; then
        echo "$name: older than ours, so the CDN server is out of date; skipping"
        rm "$tmp/$name.dmg"
        continue
    fi

    hash="$(nix hash file --type sha256 --sri "$tmp/$name.dmg")"
    if [ "$hash" = "$(old hash)" ]; then
        echo "$name: same contents"
    else
        echo "$name: changed on $modified"
        fonts_changed=1
        # The same store path as that of fetchurl, so the build below does not download it again.
        nix-store --add-fixed sha256 "$tmp/$name.dmg" > /dev/null
        if [[ "0-${modified%T*}" > "$version" ]]; then
            version="0-${modified%T*}"
        fi
    fi
    rm "$tmp/$name.dmg"

    jq --arg name "$name" --arg hash "$hash" --arg etag "$etag" --arg modified "$modified" \
        '.images[$name] = { hash: $hash, etag: $etag, lastModified: $modified }' \
        "$tmp/new.json" > "$tmp/next.json"
    mv "$tmp/next.json" "$tmp/new.json"
done

if [ -n "$fonts_changed" ]; then
    build() {
        ROOT="$root" nix --extra-experimental-features 'nix-command flakes' \
            build --impure --no-link -L --expr "
                let
                  root = builtins.getEnv \"ROOT\";
                  inherit (builtins.getFlake \"git+file://\${root}\") inputs;
                  pkgs = import inputs.nixpkgs { config.allowUnfree = true; };
                  package = pkgs.callPackage (/. + root + \"/pkgs/apple-fonts\") { };
                in
                $1"
    }

    jq --arg version "$version" '.version = $version' "$tmp/new.json" > "$sources"

    # Build with a wrong output hash to learn the right one.
    echo "Building to get the output hash"
    build 'package.overrideAttrs { outputHash = pkgs.lib.fakeHash; }' 2> "$tmp/log" || true
    output_hash="$(sed -nE 's/^ *got: +(sha256-[A-Za-z0-9+/=]+)$/\1/p' "$tmp/log")"
    if [ -z "$output_hash" ]; then
        cat "$tmp/log" >&2
        echo "error: the build failed before giving an output hash" >&2
        exit 1
    fi

    jq --arg version "$version" --arg hash "$output_hash" \
        '.version = $version | .outputHash = $hash' "$tmp/new.json" > "$tmp/next.json"
    mv "$tmp/next.json" "$tmp/new.json"
    cat "$tmp/new.json" > "$sources"
    build package
fi

cat "$tmp/new.json" > "$sources"
