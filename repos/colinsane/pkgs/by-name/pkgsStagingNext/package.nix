{
  config,
  overlays,
  nixpkgs-bootstrap,
  stdenv,
}:
import "${nixpkgs-bootstrap.staging-next}/pkgs/top-level" {
  # XXX: passing through `config` here actually has observable effects: it's not *quite* idempotent.
  # see the comment above <repo:nixos/nixpkgs:pkgs/top-level/default.nix> for more details.
  # it seems to trigger rebuilds in rare circumstances.
  inherit
    config
    overlays
    ;

  # N.B.: this has to match <repo:nixos/nixpkgs:pkgs/top-level/variants.nix:pkgsMusl>'s logic precisely,
  # otherwise composition breaks in weird ways (e.g. `pkgsStagingNext.pkgsMusl.stdenv.hostPlatform.libc != "musl"`)
  localSystem = stdenv.buildPlatform;
  ${if stdenv.hostPlatform != stdenv.buildPlatform then "crossSystem" else null} =
    stdenv.hostPlatform;

  # XXX missing `crossOverlays = ...`; it's likely that `pkgsCross.*.pkgsStagingNext` does NOT compose.
}
