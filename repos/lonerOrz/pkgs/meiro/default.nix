{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
  copyDesktopItems,
  makeDesktopItem,
  callPackage,
  glib,
  cairo,
  fontconfig,
  gdk-pixbuf,
  pango,
  harfbuzz,
  fribidi,
  graphene,
  libxkbcommon,
  wayland,
  libepoxy,
  libxext,
  libxfixes,
  libxdamage,
  libxcursor,
  libxi,
  libxrandr,
  libxinerama,
  gst_all_1,
  cups,
  libpng,
  libjpeg,
  libtiff,
  gnutls,
  tinysparql,
  gtk4,
  gtk4-layer-shell,
  libsecret,
  alsa-lib,
  vulkan-loader,
  libX11,
  ffmpeg,
  yt-dlp,
  nodejs,
}:
let
  current = lib.trivial.importJSON ./version.json;

  pname = "meiro";
  version = current.version;
  versionFile = "pkgs/meiro/version.json";

  architectures = {
    x86_64-linux = "amd64";
    aarch64-linux = "arm64";
  };

  system = stdenv.hostPlatform.system;

  releaseBase = "https://github.com/elianiva/meiro/releases/download";

  urlFor =
    version: system:
    let
      arch = architectures.${system} or (throw "meiro: unsupported system: ${system}");
    in
    "${releaseBase}/desktop-v${version}/meiro-${version}-linux-${arch}-minimal.tar.gz";

  hashUrls = lib.mapAttrs (system: _: urlFor "@VERSION@" system) architectures;

  # Atom feed avoids the GitHub API's unauthenticated rate limit.
  templateCommands = {
    VERSION = ''
      curl -fsSL https://github.com/elianiva/meiro/releases.atom |
        gawk '!found && match($0, /Repository\/[0-9]+\/desktop-v[0-9.]*<\/id>/) {
          tag = substr($0, RSTART, RLENGTH)
          sub(/^.*\/desktop-v/, "", tag)
          sub(/<.*$/, "", tag)
          print tag
          found = 1
        }'
    '';
  };

  # MyGo dlopens GTK/GLib libs by SONAME; autoPatchelf cannot add RUNPATH.
  runtimeDeps = [
    gtk4
    gtk4-layer-shell
    libsecret
    alsa-lib
    vulkan-loader
    libX11
    glib
    cairo
    fontconfig
    gdk-pixbuf
    pango
    harfbuzz
    fribidi
    graphene
    libxkbcommon
    wayland
    libepoxy
    libxext
    libxfixes
    libxdamage
    libxcursor
    libxi
    libxrandr
    libxinerama
    gst_all_1.gstreamer
    gst_all_1.gst-plugins-base
    gst_all_1.gst-plugins-bad
    cups.lib
    libpng
    libjpeg
    libtiff
    gnutls
    tinysparql
  ];
in
stdenv.mkDerivation (finalAttrs: {
  inherit pname version;

  src = fetchurl {
    url = urlFor finalAttrs.version system;
    hash = current.${system + "-hash"};
  };

  sourceRoot = ".";

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
    copyDesktopItems
  ];

  buildInputs = [ stdenv.cc.cc.lib ] ++ runtimeDeps;

  installPhase = ''
    runHook preInstall

    appDir="$out/lib/${finalAttrs.pname}"
    install -d "$appDir" "$out/bin"
    cp -r ./meiro ./bin ./icon.png ./licenses ./tray-o-mark.png ./tray-wordmark.png \
      ./THIRD-PARTY-NOTICES.md "$appDir/"

    makeWrapper "$appDir/meiro" "$out/bin/meiro" \
      --set LD_LIBRARY_PATH "${lib.makeLibraryPath runtimeDeps}" \
      --prefix PATH : "${
        lib.makeBinPath [
          ffmpeg
          yt-dlp
          nodejs
        ]
      }"

    install -Dm644 ./meiro.png "$out/share/icons/hicolor/512x512/apps/meiro.png"

    runHook postInstall
  '';

  desktopItems = [
    (makeDesktopItem {
      name = pname;
      desktopName = "Meiro";
      comment = "A lightweight desktop music player for YouTube Music";
      exec = pname;
      icon = pname;
      categories = [
        "AudioVideo"
        "Audio"
        "Music"
      ];
      terminal = false;
      startupWMClass = "meiro";
      mimeTypes = [ "x-scheme-handler/meiro" ];
    })
  ];

  passthru.updateScript = callPackage ../../utils/update.nix {
    inherit pname versionFile;

    updateMethod = "none";

    fetchMetaCommand = lib.getExe (
      callPackage ../../utils/fetch-urls.nix {
        inherit versionFile templateCommands hashUrls;
      }
    );
  };

  meta = {
    description = "Lightweight desktop music player for YouTube Music";
    homepage = "https://github.com/elianiva/meiro";
    changelog = "https://github.com/elianiva/meiro/releases/tag/desktop-v${finalAttrs.version}";
    license = lib.licenses.gpl3Only;
    platforms = builtins.attrNames architectures;
    mainProgram = pname;
  };
})
