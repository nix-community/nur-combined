{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  dpkg,
  wrapGAppsHook3,
  cairo,
  dbus,
  gdk-pixbuf,
  glib,
  glib-networking,
  gst_all_1,
  gtk3,
  libayatana-appindicator,
  libpulseaudio,
  libsecret,
  libsoup_3,
  pango,
  webkitgtk_4_1,
  xdg-utils,
  desktop-file-utils,
}:

let
  sources = {
    x86_64-linux = import ./sources/x86_64-linux.nix;
    aarch64-linux = import ./sources/aarch64-linux.nix;
  };
  source =
    sources.${stdenv.hostPlatform.system}
      or (throw "agent-wechat-bin is unsupported on ${stdenv.hostPlatform.system}");
  inherit (source) version;
in
stdenv.mkDerivation {
  pname = "agent-wechat-bin";
  inherit version;
  src = fetchurl { inherit (source) url hash; };

  nativeBuildInputs = [
    autoPatchelfHook
    dpkg
    wrapGAppsHook3
  ];
  buildInputs = [
    cairo
    dbus
    gdk-pixbuf
    glib
    glib-networking
    gst_all_1.gstreamer
    gst_all_1.gst-plugins-base
    gst_all_1.gst-plugins-good
    gst_all_1.gst-plugins-bad
    gst_all_1.gst-libav
    gtk3
    libsoup_3
    pango
    stdenv.cc.cc.lib
    webkitgtk_4_1
  ];

  # The tray and audio backends are loaded at runtime, not linked at build time.
  runtimeDependencies = [
    libayatana-appindicator
    libpulseaudio
    libsecret
  ];

  dontBuild = true;
  dontWrapGApps = true;

  installPhase = ''
    runHook preInstall

    # Tauri looks for its bundled hub, media helpers and sounds in ../lib/AgentWechat.
    mkdir -p "$out"
    mv usr/{bin,lib,share} "$out/"
    substituteInPlace "$out/share/applications/AgentWechat.desktop" \
      --replace-fail 'Exec=agent-wechat' "Exec=$out/bin/agent-wechat"

    runHook postInstall
  '';

  preFixup = ''
    wrapGApp "$out/bin/agent-wechat" --suffix PATH : "${lib.makeBinPath [ xdg-utils ]}"
    makeWrapper "$out/lib/AgentWechat/bin/wx" "$out/bin/wx" \
      --prefix PATH : "$out/lib/AgentWechat/bin"
  '';

  nativeInstallCheckInputs = [ desktop-file-utils ];
  doInstallCheck = stdenv.buildPlatform.canExecute stdenv.hostPlatform;
  installCheckPhase = ''
    runHook preInstallCheck
    desktop-file-validate "$out/share/applications/AgentWechat.desktop"
    test "$("$out/bin/wx" --version)" = "wx ${version}"
    resources="$out/lib/AgentWechat"
    "$resources/bin/ffprobe" -v error "$resources/sounds/AgentWechatSoftRing.wav"
    "$resources/bin/ffmpeg" -v error -i "$resources/sounds/AgentWechatSoftPair.wav" -f null -
    runHook postInstallCheck
  '';

  meta = {
    description = "Unofficial WeChat desktop client with the wx CLI and local API server";
    homepage = "https://github.com/thisnick/agent-wechat";
    changelog = "https://github.com/thisnick/agent-wechat/releases/tag/v${version}";
    license = with lib.licenses; [
      mit
      gpl3Only # Bundled FFmpeg and ffprobe
    ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "agent-wechat";
    platforms = builtins.attrNames sources;
  };
}
