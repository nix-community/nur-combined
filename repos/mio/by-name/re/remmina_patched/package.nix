{
  remmina,
  freerdp,
  lib,
  makeDesktopItem,
  stdenv,
}:

# nixpkgs' freerdp 3.34.2 does not build on Darwin: the shadow server's
# server/shadow/Mac/mac_clipboard.m uses `NSPasteboard.accessBehavior` and the
# `NSPasteboardAccessBehavior*` enum, which the current macOS SDK removed, so
# the build fails with "property 'accessBehavior' not found" and remmina
# cannot get its freerdp dependency. Remmina is a client only, so this variant
# builds freerdp without the server subsystem (freerdp's own `buildServer`
# option) on Darwin and keeps the default everywhere else. Version and source
# pins come from nixpkgs' remmina, so there is no update script here.
let
  # Upstream installs its .desktop files only under `if(NOT APPLE)` in
  # data/desktop/CMakeLists.txt, so desktopToDarwinBundle (already in nixpkgs'
  # remmina nativeBuildInputs) has nothing to turn into an .app bundle. Give it
  # one: the hook reads Name, Exec and Icon from the entry, and the icon comes
  # from upstream's own hicolor theme. Upstream's Linux entry runs
  # `remmina-file-wrapper`, which is also not installed on Darwin, so this one
  # starts `remmina` directly.
  desktopItem = makeDesktopItem {
    name = "org.remmina.Remmina";
    desktopName = "Remmina";
    genericName = "Remote Desktop Client";
    comment = "Connect to remote desktops";
    exec = "remmina";
    icon = "org.remmina.Remmina";
    categories = [
      "GTK"
      "GNOME"
      "Network"
    ];
    startupWMClass = "org.remmina.Remmina";
  };
in
(remmina.override {
  freerdp = freerdp.override {
    buildServer = !stdenv.hostPlatform.isDarwin;
  };
}).overrideAttrs
  (old: {
    pname = "remmina_patched";

    postInstall =
      (old.postInstall or "")
      + lib.optionalString stdenv.hostPlatform.isDarwin ''
        install -Dm644 ${desktopItem}/share/applications/org.remmina.Remmina.desktop \
          "$out/share/applications/org.remmina.Remmina.desktop"
      '';
  })
