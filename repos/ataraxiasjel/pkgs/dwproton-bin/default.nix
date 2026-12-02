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
  steamDisplayName = "dwproton";

  pname = "dwproton-bin";
  version = "dwproton-11.0-18";

  variants = {
    "x86_64-linux" = {
      toolName = "${finalAttrs.version}-x86_64";
      src = fetchzip {
        url = "https://dawn.wine/dawn-winery/dwproton/releases/download/${finalAttrs.version}/${finalAttrs.version}-x86_64.tar.xz";
        hash = "sha256-F0bNb4rRJmJv3xTrau7/u5zJhzJ2OTotkyBkprQSfng=";
      };
    };
  };

  passthru = {
    updateScript = "${
      writeShellApplication {
        name = "update-dwproton";

        runtimeInputs = [
          curl
          jq
          common-updater-scripts
        ];

        text = builtins.readFile ./update.sh;
      }
    }/bin/update-dwproton";
  };

  meta = {
    description = ''
      Dawn Winery's custom Proton fork with fixes for various games.

      (This is intended for use in the `programs.steam.extraCompatPackages` option only.)
    '';
    homepage = "https://dawn.wine/dawn-winery/dwproton";
    license = lib.licenses.bsd3;
    maintainers = with lib.maintainers; [ ataraxiasjel ];
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})).overrideAttrs
  (oa: {
    src = oa.src;
  })
