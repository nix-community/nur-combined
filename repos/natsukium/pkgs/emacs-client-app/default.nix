{
  lib,
  stdenv,
  writeText,
  emacs,
}:

let
  version = lib.getVersion emacs;

  infoPlist = writeText "emacs-client-Info.plist" (
    lib.generators.toPlist { escape = true; } {
      CFBundleDevelopmentRegion = "English";
      CFBundleExecutable = "EmacsClient";
      CFBundleIconFile = "Emacs.icns";
      CFBundleIdentifier = "org.gnu.EmacsClient";
      CFBundleInfoDictionaryVersion = "6.0";
      CFBundleName = "Emacs Client";
      CFBundleDisplayName = "Emacs Client";
      CFBundleGetInfoString = "Emacs Client ${version}";
      CFBundlePackageType = "APPL";
      CFBundleSignature = "????";
      CFBundleShortVersionString = version;
      CFBundleVersion = version;
      LSApplicationCategoryType = "public.app-category.productivity";
      NSHighResolutionCapable = true;
      # upstream stamps the current year here, which would make the build
      # depend on the clock
      NSHumanReadableCopyright = "Copyright (C) Free Software Foundation, Inc.";
      CFBundleDocumentTypes = [
        {
          CFBundleTypeRole = "Editor";
          CFBundleTypeName = "Text Document";
          LSItemContentTypes = [
            "public.text"
            "public.plain-text"
            "public.source-code"
            "public.script"
            "public.shell-script"
            "public.data"
          ];
        }
      ];
      CFBundleURLTypes = [
        {
          CFBundleURLName = "Org Protocol";
          CFBundleURLSchemes = [ "org-protocol" ];
        }
      ];
    }
  );
in
stdenv.mkDerivation {
  pname = "emacs-client-app";
  inherit version;

  dontUnpack = true;

  buildPhase = ''
    runHook preBuild

    $CC -O2 -Wall -fobjc-arc -framework AppKit \
      -DEMACS_BINDIR='"${emacs}/bin"' \
      -o EmacsClient ${./emacs-client.m}

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    app="$out/Applications/Emacs Client.app"
    install -Dm755 EmacsClient "$app/Contents/MacOS/EmacsClient"
    install -Dm644 ${emacs}/Applications/Emacs.app/Contents/Resources/Emacs.icns \
      "$app/Contents/Resources/Emacs.icns"
    install -Dm644 ${infoPlist} "$app/Contents/Info.plist"
    printf 'APPL????' > "$app/Contents/PkgInfo"

    runHook postInstall
  '';

  meta = {
    description = "Launch Services front-end for emacsclient, ported from emacs-plus";
    longDescription = ''
      Pass the Emacs that serves the daemon as `emacs`, typically the
      emacs.pkgs.withPackages wrapper, so that a daemon started on demand
      loads the same packages.
    '';
    homepage = "https://github.com/d12frosted/homebrew-emacs-plus";
    license = lib.licenses.gpl3Plus;
    platforms = lib.platforms.darwin;
  };
}
