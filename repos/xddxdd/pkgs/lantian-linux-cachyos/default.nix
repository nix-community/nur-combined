{
  inputs,
  lib,
  mode ? null,
  pkgs,
  ...
}@importArgs:
let
  prefix = "linux-cachyos-";

  kernels =
    if builtins.hasAttr pkgs.stdenv.hostPlatform.system inputs.nix-cachyos-kernel.legacyPackages then
      (inputs.nix-cachyos-kernel.overlays.pinned pkgs pkgs).cachyosKernels
    else
      { };

  inCI = mode == "ci" || mode == "hydra";

  filteredKernels =
    if inCI then
      lib.filterAttrs (n: _: n == "${prefix}latest-lto") kernels
    else
      lib.filterAttrs (n: v: lib.hasPrefix "${prefix}latest" n) kernels;
in
lib.mapAttrs' (
  n: v:
  let
    splitted = lib.splitString "-" v.version;
    ver0 = builtins.elemAt splitted 0;
    major = lib.versions.pad 2 ver0;

    patches = pkgs.callPackage ./patches { };
  in
  lib.nameValuePair (lib.removePrefix prefix n) (
    (v.override (orig: {
      autoModules = true;
      ignoreConfigErrors = true;
      modDirVersion = "${ver0}-lantian-cachy";
      patches = (orig.patches or [ ]) ++ patches.getPatches major;
      structuredExtraConfig = (import (./custom-config + "/${major}.nix") importArgs) // {
        LOCALVERSION = lib.kernel.freeform "-lantian-cachy";
      };
    })).overrideAttrs
      (_: {
        __structuredAttrs = true;
        strictDeps = true;
      })
  )
) filteredKernels
