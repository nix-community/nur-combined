{
  gaze,
  lib,
  runCommand,
  gettext,
}:

let
  uuid = "gaze@gundulabs.com";
in
runCommand "gaze-cinnamon-extension-${gaze.version}"
  {
    # The extension ships files from the daemon's source tree and follows its version.
    inherit (gaze) src;

    nativeBuildInputs = [ gettext ];

    passthru.extensionUuid = uuid;

    meta = {
      description = "Cinnamon Spices extension for Gaze facial authentication";
      homepage = "https://gaze.gundulabs.com";
      changelog = "https://github.com/GunduLabs/gaze/releases/tag/v${gaze.version}";
      license = lib.licenses.gpl3Plus;
      maintainers = with lib.maintainers; [ ccicnce113424 ];
      platforms = lib.platforms.linux;
    };
  }
  ''
    extension=$out/share/cinnamon/extensions/${uuid}
    install -Dm644 "$src/integrations/cinnamon/metadata.json" -t "$extension"
    install -Dm644 "$src/integrations/cinnamon/extension.js" -t "$extension"
    install -Dm644 "$src/integrations/cinnamon/settings-schema.json" -t "$extension"
    bash "$src/scripts/build-locales.sh" "$src/integrations/cinnamon/po" "$out/share/locale"
  ''
