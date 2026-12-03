# Packaging adapted from https://github.com/nobbmaestro/wine-stable-nix
# Binaries: https://github.com/Gcenx/macOS_Wine_builds
{ callPackage }:
callPackage ./generic.nix {
  channel = "staging";
  version = "11.21";
  hash = "sha256-17zVq/TfJ6rjl6eJiu8HT+pKLgtR4KVaqWWVF7v51FI=";
  appName = "Wine Staging.app";
}
