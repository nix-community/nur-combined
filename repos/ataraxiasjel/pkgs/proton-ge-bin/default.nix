{
  lib,
  stdenvNoCC,
  fetchzip,
  writeShellApplication,
  curl,
  jq,
  common-updater-scripts,
  mkProtonBinDerivation ? null,
}:

let
  mkProtonBin =
    if mkProtonBinDerivation != null then
      mkProtonBinDerivation
    else
      import ../proton-bin/mk-proton-bin-derivation.nix { inherit lib stdenvNoCC; };
in
# nix-update locates the file to edit from the position of the `src`
# attribute. The helper defines `src` in nixpkgs (or in the vendored
# helper), outside this file, so `nix-update --flake` aborts with
# "not in <flake>". Re-declaring `src` here keeps the position in this
# file so nix-update finds and commits the change.
(mkProtonBin (finalAttrs: {
  steamDisplayName = "GE-Proton";

  pname = "proton-ge-bin";
  version = "GE-Proton11-15";

  variants = {
    "x86_64-linux" = {
      toolName = "${finalAttrs.version}-x86_64";
      src = fetchzip {
        url = "https://github.com/GloriousEggroll/proton-ge-custom/releases/download/${finalAttrs.version}/${finalAttrs.version}-x86_64.tar.gz";
        hash = "sha256-JB9T6eHdrsDPg91IoAdQ9OHpRzGLRj/rSwBkUOF5miw=";
      };
    };
    "aarch64-linux" = {
      toolName = "${finalAttrs.version}-aarch64";
      src = fetchzip {
        url = "https://github.com/GloriousEggroll/proton-ge-custom/releases/download/${finalAttrs.version}/${finalAttrs.version}-aarch64.tar.gz";
        hash = "sha256-AzH1rZFqEH8sovZZfJykvsEmCedEZWigQFHWHl6/PdE=";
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
