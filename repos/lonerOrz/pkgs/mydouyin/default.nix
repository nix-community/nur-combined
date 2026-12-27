{
  lib,
  stdenv,
  fetchurl,
  makeWrapper,
  callPackage,
  wrapGAppsHook3,
  glib,
  gtk3,
  webkitgtk_4_1,
  gst_all_1,
  libayatana-appindicator,
  libappindicator-gtk3,
  gtk-layer-shell,
  libsecret,
  libpulseaudio,
  alsa-lib,
}:

let
  current = lib.trivial.importJSON ./version.json;
  pname = "mydouyin";
  version = current.version;
  versionFile = "pkgs/mydouyin/version.json";
  releaseBase = "https://github.com/margbug01/MyDouyin/releases/download/v${version}";

  inherit (gst_all_1)
    gstreamer
    gst-plugins-base
    gst-plugins-good
    gst-plugins-bad
    gst-plugins-ugly
    gst-libav
    ;

  gstPackages = [
    gstreamer
    gst-plugins-base
    gst-plugins-good
    gst-plugins-bad
    gst-plugins-ugly
    gst-libav
  ];

  gstPluginPath = lib.makeSearchPath "lib/gstreamer-1.0" (map lib.getLib gstPackages);

  runtimeDeps = map lib.getLib (
    [
      glib
      gtk3
      webkitgtk_4_1
      libayatana-appindicator
      libappindicator-gtk3
      gtk-layer-shell
      libsecret
      libpulseaudio
      alsa-lib
    ]
    ++ gstPackages
  );
in
stdenv.mkDerivation (finalAttrs: {
  inherit pname version;

  src = fetchurl {
    url = "${releaseBase}/mydouyin-${version}-linux-amd64.tar.gz";
    hash = current.x86_64-linux-hash;
  };
  sourceRoot = ".";

  nativeBuildInputs = [
    makeWrapper
    wrapGAppsHook3
  ];
  buildInputs = runtimeDeps;

  dontConfigure = true;
  dontBuild = true;
  dontWrapGApps = true;

  installPhase = ''
    runHook preInstall

    install -Dm755 mydouyin "$out/libexec/mydouyin/mydouyin"
    install -Dm644 mydouyin.png "$out/share/icons/hicolor/512x512/apps/mydouyin.png"
    install -Dm644 mydouyin.desktop "$out/share/applications/mydouyin.desktop"

    runHook postInstall
  '';

  postFixup = ''
    makeWrapper "$out/libexec/mydouyin/mydouyin" "$out/bin/mydouyin" \
      "''${gappsWrapperArgs[@]}" \
      --prefix PATH : "${lib.makeBinPath [ gstreamer.bin ]}" \
      --set GST_PLUGIN_SYSTEM_PATH_1_0 "${gstPluginPath}" \
      --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath runtimeDeps}"
  '';

  passthru.updateScript = callPackage ../../utils/update.nix {
    inherit pname versionFile;
    updateMethod = "none";
    fetchMetaCommand = lib.getExe (
      callPackage ../../utils/fetch-urls.nix {
        inherit versionFile;
        hashUrls = {
          x86_64-linux = "https://github.com/margbug01/MyDouyin/releases/download/v@VERSION@/mydouyin-@VERSION@-linux-amd64.tar.gz";
        };
        templateCommands = {
          VERSION = ''
            ${
              (callPackage ../../utils/fetcher.nix { }).githubRelease {
                owner = "margbug01";
                repo = "MyDouyin";
              }
            } | jq -er '.version'
          '';
        };
      }
    );
  };

  meta = {
    description = "Open-source native multi-platform client for Douyin and other video, live and audio platforms";
    homepage = "https://github.com/margbug01/MyDouyin";
    license = lib.licenses.asl20;
    platforms = [ "x86_64-linux" ];
    mainProgram = pname;
    maintainers = with lib.maintainers; [ lonerOrz ];
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };
})
