{
  remmina,
  freerdp,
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
(remmina.override {
  freerdp = freerdp.override {
    buildServer = !stdenv.hostPlatform.isDarwin;
  };
}).overrideAttrs
  (_: {
    pname = "remmina_patched";
  })
