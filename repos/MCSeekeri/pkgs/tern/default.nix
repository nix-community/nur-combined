{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  autoAddDriverRunpath,
  copyDesktopItems,
  makeDesktopItem,
  makeWrapper,
  nix-update-script,
  versionCheckHook,
  alsa-lib,
  fontconfig,
  glib-networking,
  libglvnd,
  libpulseaudio,
  libx11,
  libxcb,
  libxkbcommon,
  pam,
  pipewire,
  vulkan-loader,
  wayland,
  webkitgtk_4_1,
  withPipeWire ? false,
  withWebEngine ? false,
}:

let
  iconVersion = "1.0.5";

  icon =
    path: hash:
    fetchurl {
      url = "https://raw.githubusercontent.com/stencil-hq/tern/v${iconVersion}/app/tern/assets/icon/${path}";
      inherit hash;
    };

  icon16 = icon "png/tern-16.png" "sha256-6xmsp2IKL4PnWf8up4mIes47lspFKGTAtmsmYnWXNpk=";
  icon32 = icon "png/tern-32.png" "sha256-iQ7u3v8MEeL3vcOh03J8F6Bq6XNVWTJZY+29CGsZHPQ=";
  icon48 = icon "png/tern-48.png" "sha256-CHxkYdCCXn1QaTK9OGIwVjBol1XoZvsBR0kLwcYr1ns=";
  icon64 = icon "png/tern-64.png" "sha256-jBNS7Wq308D1xiVM3bAS81lrFqKtVMFEhL1w4w5tEiQ=";
  icon128 = icon "png/tern-128.png" "sha256-lEa+dZLwvxnW+p4ShHXK6PO9VJTl61HPebYA0U3hSyI=";
  icon256 = icon "png/tern-256.png" "sha256-3fF8i/KpGAO5A5gTHZ9SnDK571HKN3h1DVjqThQuLso=";
  icon512 = icon "png/tern-512.png" "sha256-vTXF31CyMA9br2yNALaonrxTClJWZBXXdPZwXt+3Cp8=";
  iconSvg = icon "tern.svg" "sha256-7lsfCsQSzWGKK6/GTQEaqNVnokq9e/fh19qyiGNXh4M=";

  runtimeLibs = [
    alsa-lib
    fontconfig.lib
    glib-networking
    libglvnd
    libpulseaudio
    libx11
    libxcb
    libxkbcommon
    pam
    vulkan-loader
    wayland
  ]
  ++ lib.optionals withPipeWire [ pipewire ]
  ++ lib.optionals withWebEngine [ webkitgtk_4_1 ];

  fileMimeTypes = [
    "text/plain"
    "text/markdown"
    "text/x-source"
    "application/json"
    "application/jsonc"
    "application/json5"
    "application/jsonl"
    "application/x-ndjson"
    "application/toml"
    "application/yaml"
    "application/x-yaml"
    "text/yaml"
    "text/x-ini"
    "text/x-java-properties"
    "text/x-just"
    "application/bson"
    "application/msgpack"
    "application/x-msgpack"
    "application/cbor"
    "image/png"
    "image/jpeg"
    "image/gif"
    "image/webp"
    "image/bmp"
    "image/x-icon"
    "image/tiff"
    "image/x-tga"
    "image/vnd-ms.dds"
    "image/ktx"
    "image/ktx2"
    "image/x-basis"
    "image/avif"
    "image/vnd.adobe.photoshop"
    "image/vnd.radiance"
    "image/jp2"
    "image/x-win-bitmap"
    "image/x-icns"
    "application/x-navi-animation"
    "image/vnd.zbrush.pcx"
    "image/x-sgi"
    "image/x-cmu-raster"
    "image/x-xbitmap"
    "image/x-xpixmap"
    "image/vnd.wap.wbmp"
    "image/x-portable-anymap"
    "image/x-portable-floatmap"
    "image/qoi"
    "image/x-farbfeld"
    "image/x-raw"
    "image/jxl"
    "image/x-exr"
    "image/svg+xml"
    "text/vnd.mermaid"
    "text/vnd.graphviz"
    "application/pdf"
    "audio/mpeg"
    "audio/mp4"
    "audio/wav"
    "audio/aac"
    "audio/flac"
    "audio/ogg"
    "audio/opus"
    "audio/aiff"
    "audio/x-ms-wma"
    "video/mp4"
    "video/quicktime"
    "video/webm"
    "video/x-matroska"
    "video/x-msvideo"
    "application/vnd.openxmlformats-officedocument.presentationml.presentation"
    "font/ttf"
    "font/otf"
    "font/collection"
    "font/woff"
    "font/woff2"
    "application/rtf"
    "text/rtf"
    "application/vnd.oasis.opendocument.text"
    "application/epub+zip"
    "message/rfc822"
    "application/mbox"
    "text/calendar"
    "text/vcard"
    "application/x-pem-file"
    "application/pkix-cert"
    "application/pkcs10"
    "application/x-pkcs12"
    "application/pgp-keys"
    "application/pgp-encrypted"
    "application/x-plist"
    "application/x-apple-aspen-config"
    "application/x-bittorrent"
    "audio/midi"
    "application/x-ms-shortcut"
    "application/octet-stream"
    "application/zip"
    "application/x-tar"
    "application/gzip"
    "application/x-7z-compressed"
    "application/x-xar"
    "text/org"
    "text/x-org"
    "text/x-rst"
    "text/asciidoc"
    "application/x-troff-man"
    "text/troff"
    "model/vnd.collada+xml"
    "model/3mf"
    "application/x-amf"
    "model/x3d+xml"
    "application/x-sqbpro"
    "application/x-ipynb+json"
    "application/vnd.sqlite3"
    "application/x-sqlite3"
    "application/vnd.apache.parquet"
    "text/csv"
    "text/tab-separated-values"
    "application/har+json"
    "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
    "application/vnd.ms-excel.sheet.macroEnabled.12"
    "application/vnd.oasis.opendocument.spreadsheet"
    "application/vnd.ms-excel"
    "application/vnd.apache.arrow.file"
    "application/vnd.apache.arrow.stream"
    "application/avro"
    "application/vnd.tcpdump.pcap"
    "application/x-pcapng"
    "application/x-subrip"
    "text/vtt"
  ];
in
stdenv.mkDerivation (finalAttrs: {
  pname = "tern";
  version = "1.0.6";

  src = fetchurl {
    url = "https://github.com/stencil-hq/tern/releases/download/v${finalAttrs.version}/Tern-${finalAttrs.version}-linux-${
      if stdenv.hostPlatform.isAarch64 then "arm64" else "x86_64"
    }.tar.gz";
    hash =
      if stdenv.hostPlatform.isAarch64 then
        "sha256-HNh6Zi6EsqPaIFR/8qndx6199c4/DrvV2hl5KvnNhXY="
      else
        "sha256-f8yho0RAT8ktccT6MmWPC/2yqGMHGTrukiwvLpYdKvs=";
  };

  nativeBuildInputs = [
    autoPatchelfHook
    autoAddDriverRunpath
    copyDesktopItems
    makeWrapper
    versionCheckHook
  ];

  buildInputs = [ stdenv.cc.cc.lib ];

  runtimeDependencies = runtimeLibs;

  sourceRoot = "tern";
  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    install -Dm755 tern "$out/libexec/tern"
    makeWrapper "$out/libexec/tern" "$out/bin/tern" \
      --prefix GIO_EXTRA_MODULES : "${glib-networking}/lib/gio/modules"

    install -Dm644 LICENSE "$out/share/licenses/tern/LICENSE"
    install -Dm644 THIRD-PARTY-NOTICES.txt "$out/share/licenses/tern/THIRD-PARTY-NOTICES.txt"

    install -Dm644 ${icon16} "$out/share/icons/hicolor/16x16/apps/so.stencil.tern.png"
    install -Dm644 ${icon32} "$out/share/icons/hicolor/32x32/apps/so.stencil.tern.png"
    install -Dm644 ${icon48} "$out/share/icons/hicolor/48x48/apps/so.stencil.tern.png"
    install -Dm644 ${icon64} "$out/share/icons/hicolor/64x64/apps/so.stencil.tern.png"
    install -Dm644 ${icon128} "$out/share/icons/hicolor/128x128/apps/so.stencil.tern.png"
    install -Dm644 ${icon256} "$out/share/icons/hicolor/256x256/apps/so.stencil.tern.png"
    install -Dm644 ${icon512} "$out/share/icons/hicolor/512x512/apps/so.stencil.tern.png"
    install -Dm644 ${iconSvg} "$out/share/icons/hicolor/scalable/apps/so.stencil.tern.svg"

    install -Dm644 /dev/stdin "$out/share/xfce4/helpers/so.stencil.tern.desktop" <<EOF
    [Desktop Entry]
    Type=X-XFCE-Helper
    Name=Tern
    X-XFCE-Category=TerminalEmulator
    X-XFCE-Commands='$out/bin/tern';
    X-XFCE-CommandsWithParameter='$out/bin/tern' -e "%s";
    Icon=so.stencil.tern
    NoDisplay=true
    EOF

    runHook postInstall
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "so.stencil.tern";
      desktopName = "Tern";
      genericName = "Terminal Emulator";
      comment = "A multiplexing terminal with the workspace wired in";
      exec = "tern";
      icon = "so.stencil.tern";
      terminal = false;
      categories = [
        "System"
        "TerminalEmulator"
      ];
      keywords = [
        "terminal"
        "console"
        "shell"
        "workspace"
        "multiplexer"
      ];
      startupWMClass = "so.stencil.tern";
      startupNotify = true;
      extraConfig = {
        X-TerminalArgExec = "-e";
      };
    })
    (makeDesktopItem {
      name = "so.stencil.tern.open";
      desktopName = "Tern";
      comment = "Open files in Tern";
      exec = "tern --open-file %f";
      icon = "so.stencil.tern";
      terminal = false;
      noDisplay = true;
      mimeTypes = fileMimeTypes;
    })
    (makeDesktopItem {
      name = "so.stencil.tern.url";
      desktopName = "Tern";
      comment = "Open links in Tern";
      exec = "tern --open-url %u";
      icon = "so.stencil.tern";
      terminal = false;
      noDisplay = true;
      mimeTypes = [ "x-scheme-handler/tern" ];
    })
  ];

  doInstallCheck = true;

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--version-regex"
      "v(.*)"
    ];
  };

  meta = {
    description = "Native multiplexing terminal with the workspace wired in";
    longDescription = ''
      Tern is a Rust-native terminal emulator built on StencilKit. Its panes
      run in a per-user session daemon, so sessions survive closing the window
      or rebooting, and it brings git, editor, browser, notebook and agent panes
      beside the shell. This package installs the Linux release together with
      its desktop entry, icons, file handlers and XFCE helper.
    '';
    homepage = "https://stencil.so/tern";
    changelog = "https://github.com/stencil-hq/tern/releases/tag/v${finalAttrs.version}";
    downloadPage = "https://github.com/stencil-hq/tern/releases";
    license = lib.licenses.mit;
    mainProgram = "tern";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    maintainers = with lib.maintainers; [ MCSeekeri ];
  };
})
