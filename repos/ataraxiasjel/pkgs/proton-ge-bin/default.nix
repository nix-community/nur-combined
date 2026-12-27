{
  lib,
  fetchzip,
  writeShellApplication,
  curl,
  jq,
  nix,
  common-updater-scripts,
  mkProtonBinDerivation,
}:

# nix-update locates the file to edit from the position of the `src`
# attribute. The helper defines `src` in nixpkgs, outside this file, so
# `nix-update --flake` aborts with "not in <flake>". Re-declaring `src`
# here keeps the position in this file so nix-update finds and commits
# the change.
(mkProtonBinDerivation (finalAttrs: {
  steamDisplayName = "GE-Proton";

  pname = "proton-ge-bin";
  version = "GE-Proton11-20";

  variants = {
    "x86_64-linux" = {
      toolName = "${finalAttrs.version}-x86_64";
      src = fetchzip {
        url = "https://github.com/GloriousEggroll/proton-ge-custom/releases/download/${finalAttrs.version}/${finalAttrs.version}-x86_64.tar.gz";
        hash = "sha256-uc5/ZGYB2IMo8oVQbzygurX/45JOjYEogs2dVX9Cq0c=";
      };
    };
    "aarch64-linux" = {
      toolName = "${finalAttrs.version}-aarch64";
      src = fetchzip {
        url = "https://github.com/GloriousEggroll/proton-ge-custom/releases/download/${finalAttrs.version}/${finalAttrs.version}-aarch64.tar.gz";
        hash = "sha256-FYxnTJ9+ScaJ60n6HIi8unTJl/F5W/Adn6Lr7lP75D0=";
      };
    };
  };

  passthru = {
    updateScript = "${
      writeShellApplication {
        name = "update-proton-ge";

        runtimeInputs = [
          curl
          jq
          nix
          common-updater-scripts
        ];

        text = builtins.readFile ./update.sh;
      }
    }/bin/update-proton-ge";
  };

  meta = {
    description = ''
      Compatibility tool for Steam Play based on Wine and additional components.

      (This is intended for use in the `programs.steam.extraCompatPackages` option only.)
    '';
    homepage = "https://github.com/GloriousEggroll/proton-ge-custom";
    license = lib.licenses.bsd3;
    maintainers = with lib.maintainers; [ ataraxiasjel ];
  };
})).overrideAttrs
  (oa: {
    src = oa.src;
  })
