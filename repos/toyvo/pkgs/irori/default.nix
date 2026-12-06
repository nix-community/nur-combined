# Irori game launcher (https://github.com/irori-app/irori), nightly source build.
#
# Upstream's own flake.nix only wraps old prebuilt Linux tarballs; this package
# builds `irori` + `irori-sign-in` from source so `tack update` on the `irori`
# input is a new nightly. Linux-only; Darwin stays on the Homebrew cask.
{
  callPackage,
  fetchFromGitHub,
  inputs ? (import ../../.tack) { },
  lib,
  ...
}:
let
  pinned = builtins.fromJSON (builtins.readFile ./versions.json);
  src =
    inputs.irori or (fetchFromGitHub {
      owner = "irori-app";
      repo = "irori";
      inherit (pinned) rev hash;
    });
  ourLib = import ../../lib { inherit lib inputs; };
  lib' = lib.recursiveUpdate lib ourLib;
in
callPackage ./derivation.nix {
  lib = lib';
  inherit src;
  inherit (pinned) version;
}
