{
  lib,
  fetchzip,
  writeShellApplication,
  curl,
  jq,
  nix,
  common-updater-scripts,
  mkProtonBinDerivation,
  # null installs the native build (x86_64 on x86_64, arm64 on aarch64);
  # "x86_64_v3" installs the x86-64-v3 build on x86_64.
  variant ? null,
}:

# nix-update locates the file to edit from the position of the `src`
# attribute. The helper defines `src` in nixpkgs, outside this file, so
# `nix-update --flake` aborts with "not in <flake>". Re-declaring `src`
# here keeps the position in this file so nix-update finds and commits
# the change.
(mkProtonBinDerivation (finalAttrs: {
  pname = "proton-cachyos-bin" + lib.optionalString (variant == "x86_64_v3") "-v3";
  version = "11.0-20261203";

  steamDisplayName = if variant == "x86_64_v3" then "Proton-CachyOS-v3" else "Proton-CachyOS";

  variants =
    let
      variantData = {
        x86_64 = {
          system = "x86_64-linux";
          asset = "x86_64";
          hash = "sha256-e+Kp7hejh741imop5Sc4I45NuVIye4tKWZnrMzfeXSQ=";
        };
        x86_64_v3 = {
          system = "x86_64-linux";
          asset = "x86_64_v3";
          hash = "sha256-NvZqYRqNwcvPDdwfevQrm7tbOT4LxIO/9zAM8T+abro=";
        };
        arm64 = {
          system = "aarch64-linux";
          asset = "arm64";
          hash = "sha256-Mwi4hHaMpdaJRsZXNdJEaBqg66mL/gGd9ugymWk8iUI=";
        };
      };

      selected =
        if variant == null then
          [
            "x86_64"
            "arm64"
          ]
        else if builtins.hasAttr variant variantData then
          [ variant ]
        else
          throw "proton-cachyos-bin: unknown variant '${variant}'";
    in
    builtins.listToAttrs (
      map (
        name:
        let
          v = variantData.${name};
        in
        lib.nameValuePair v.system {
          toolName = "proton-cachyos-${finalAttrs.version}-slr-${v.asset}";
          src = fetchzip {
            url = "https://github.com/CachyOS/proton-cachyos/releases/download/cachyos-${finalAttrs.version}-slr/proton-cachyos-${finalAttrs.version}-slr-${v.asset}.tar.xz";
            inherit (v) hash;
          };
        }
      ) selected
    );

  # Upstream tags releases as `cachyos-<version>-slr`.
  passthru = {
    updateScript = "${
      writeShellApplication {
        name = "update-proton-cachyos";

        runtimeInputs = [
          curl
          jq
          nix
          common-updater-scripts
        ];

        text = builtins.readFile ./update.sh;
      }
    }/bin/update-proton-cachyos";
    # The default package's update script updates every variant.
    skipBulkUpdate = variant == "x86_64_v3";
  };

  meta = {
    description = ''
      Compatibility tool for Steam Play based on Wine and additional components.

      (This is intended for use in the `programs.steam.extraCompatPackages` option only.)
    '';
    homepage = "https://github.com/CachyOS/proton-cachyos";
    license = lib.licenses.bsd3;
    maintainers = with lib.maintainers; [ ataraxiasjel ];
  };
})).overrideAttrs
  (oa: {
    src = oa.src;
  })
