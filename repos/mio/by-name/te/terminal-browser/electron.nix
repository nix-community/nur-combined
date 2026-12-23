{
  lib,
  stdenv,
  nixpkgs_pkgs,
  makeWrapper,
  wrapGAppsHook3,
  glib,
  gtk3,
  gtk4,
  git,
  src,
}:

# Build terminal-browser's patched Electron runtime from source.
#
# The build reuses nixpkgs' electron-source packaging (same Chromium/Electron
# build system and pinned gclient dependencies) with terminal-browser's pinned
# Electron version and patch series.  The patch series lives in the pinned
# terminal-browser source tree, so it moves with the source revision.
let
  info = lib.importJSON ./electron-info.json;

  electronUnwrapped =
    (nixpkgs_pkgs.callPackage "${nixpkgs_pkgs.path}/pkgs/development/tools/electron/common.nix" {
      inherit info;
    }).overrideAttrs
      (
        finalAttrs: prevAttrs: {
          nativeBuildInputs = prevAttrs.nativeBuildInputs ++ [ git ];

          # Apply terminal-browser's patches to the Electron tree before
          # nixpkgs' electron patch loop runs.  That loop then applies the
          # Chromium patches added by this series as well.
          postPatch = ''
            for patch in ${src}/pixel/electron/patches/*.patch; do
              echo "applying $(basename "$patch")"
              git apply -p1 --directory=electron "$patch"
            done
          ''
          + "\n"
          + prevAttrs.postPatch;

          # electron 45.5.0's build/args/all.gn adds node_path and
          # produce_v8_compile_hints; nixpkgs' electron gnFlags mirrors all.gn
          # manually, so carry the new flags here.
          gnFlags =
            prevAttrs.gnFlags + " node_path=\"//third_party/electron_node\" produce_v8_compile_hints=false";

          # Chromium's configurePhase embeds the gn args at evaluation time, so
          # rewrite the embedded --args string with the extended gnFlags.
          configurePhase =
            lib.replaceStrings
              [ "--args=${lib.escapeShellArg prevAttrs.gnFlags}" ]
              [ "--args=${lib.escapeShellArg finalAttrs.gnFlags}" ]
              prevAttrs.configurePhase;
        }
      );
in
electronUnwrapped.overrideAttrs (
  finalAttrs: prevAttrs: {
    nativeBuildInputs =
      prevAttrs.nativeBuildInputs
      ++ [ makeWrapper ]
      ++ lib.optional stdenv.hostPlatform.isLinux wrapGAppsHook3;

    buildInputs =
      prevAttrs.buildInputs
      ++ lib.optionals stdenv.hostPlatform.isLinux [
        glib
        gtk3
        gtk4
      ];

    dontWrapGApps = true;

    # Match the upstream release layout: the Electron executable is named
    # pixel, and Darwin gets the pixel bundle identifiers and LSUIElement.
    postFixup =
      prevAttrs.postFixup
      + lib.optionalString stdenv.hostPlatform.isLinux ''
        mv $out/libexec/electron/electron $out/libexec/electron/pixel
        makeWrapper $out/libexec/electron/pixel $out/bin/electron "''${gappsWrapperArgs[@]}"
      ''
      + lib.optionalString stdenv.hostPlatform.isDarwin ''
        app=$out/libexec/electron/Electron.app
        mv "$app/Contents/MacOS/Electron" "$app/Contents/MacOS/pixel"
        /usr/libexec/PlistBuddy -c "Add :LSUIElement bool true" "$app/Contents/Info.plist" 2>/dev/null \
          || /usr/libexec/PlistBuddy -c "Set :LSUIElement true" "$app/Contents/Info.plist"
        /usr/libexec/PlistBuddy \
          -c "Set :CFBundleExecutable pixel" \
          -c "Set :CFBundleName pixel" \
          -c "Set :CFBundleDisplayName pixel" \
          -c "Set :CFBundleIdentifier dev.zenbu.pixel" \
          "$app/Contents/Info.plist"
        makeWrapper "$app/Contents/MacOS/pixel" $out/bin/electron
      '';

    passthru = prevAttrs.passthru // {
      executable =
        if stdenv.hostPlatform.isDarwin then
          "${finalAttrs.finalPackage}/libexec/electron/Electron.app/Contents/MacOS/pixel"
        else
          "${finalAttrs.finalPackage}/libexec/electron/pixel";
      inherit info;
    };

    meta = prevAttrs.meta // {
      description = "Patched Electron runtime for terminal-browser (built from source)";
      sourceProvenance = with lib.sourceTypes; [ fromSource ];
    };
  }
)
