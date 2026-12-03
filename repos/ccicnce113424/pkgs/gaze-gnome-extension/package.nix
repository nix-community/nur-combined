{
  gaze,
  lib,
  runCommand,
  gettext,
  glib,
}:

let
  uuid = "gaze@gundulabs.com";
  pname = "gaze-gnome-extension";
in
runCommand "${pname}-${gaze.version}"
  {
    # The extension ships files from the daemon's source tree and follows its version.
    inherit (gaze) src;

    nativeBuildInputs = [
      gettext
      glib
    ];

    passthru.extensionUuid = uuid;

    meta = {
      description = "GNOME Shell extension for Gaze facial authentication";
      homepage = "https://gaze.gundulabs.com";
      changelog = "https://github.com/GunduLabs/gaze/releases/tag/v${gaze.version}";
      license = lib.licenses.gpl3Plus;
      maintainers = with lib.maintainers; [ ccicnce113424 ];
      platforms = lib.platforms.linux;
    };
  }
  ''
    extension=$out/share/gnome-shell/extensions/${uuid}
    install -Dm644 "$src/integrations/gnome-shell/metadata.json" -t "$extension"
    install -Dm644 "$src/integrations/gnome-shell/extension.js" -t "$extension"
    install -Dm644 "$src/integrations/gnome-shell/prefs.js" -t "$extension"
    # GNOME Shell looks the settings schema up inside the extension directory.
    install -Dm644 "$src/packaging/config/org.gnome.shell.extensions.gaze.gschema.xml" -t "$extension/schemas"
    glib-compile-schemas --strict "$extension/schemas"

    # Shell translations come from the extension's own catalogs.
    bash "$src/scripts/build-locales.sh" "$src/integrations/gnome-shell/po" "$extension/locale"

    # The GNOME session puts $out/share/gsettings-schemas/$name on
    # XDG_DATA_DIRS, which is what makes `gsettings` and the preferences window
    # find the schema outside a running shell.
    schemadir=$out/share/gsettings-schemas/${pname}/glib-2.0/schemas
    install -Dm644 "$src/packaging/config/org.gnome.shell.extensions.gaze.gschema.xml" -t "$schemadir"
    glib-compile-schemas --strict "$schemadir"
  ''
