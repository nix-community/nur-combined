# if an expression `nix-build -A ATTRPATH` fails:
# > error: Refusing to evaluate package ... because it has problems:
# > - broken: This package is broken.
#
# then, either:
# - `nix-build -A pkgsBroken.ATTRPATH`
# - or: `NIXPKGS_ALLOW_BROKEN=1 nix-build -A ATTRPATH`
{
  config,
  overlays,
  stdenv,
  path,
}:
import "${path}/pkgs/top-level" {
  # XXX: passing through `config` here actually has observable effects: it's not *quite* idempotent.
  # see the comment above <repo:nixos/nixpkgs:pkgs/top-level/default.nix> for more details.
  # it seems to trigger rebuilds in rare circumstances.
  inherit overlays;
  config = config // {
    allowBroken = true;
  };

  # N.B.: this has to match <repo:nixos/nixpkgs:pkgs/top-level/variants.nix:pkgsMusl>'s logic precisely,
  # otherwise composition breaks in weird ways (e.g. `pkgsBroken.pkgsMusl.stdenv.hostPlatform.libc != "musl"`)
  localSystem = stdenv.buildPlatform;
  ${if stdenv.hostPlatform != stdenv.buildPlatform then "crossSystem" else null} =
    stdenv.hostPlatform;

  # XXX missing `crossOverlays = ...`; it's likely that `pkgsCross.*.pkgsBroken` does NOT compose.
}
