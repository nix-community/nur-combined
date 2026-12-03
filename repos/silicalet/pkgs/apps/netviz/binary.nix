{
  autoPatchelfHook,
  fetchurl,
  gdk-pixbuf,
  glib,
  gtk3,
  lib,
  libsoup_3,
  stdenv,
  webkitgtk_4_1,
  wrapGAppsHook3,
}:

let
  source = import ./sources/x86_64-linux.nix;
  inherit (source) version;
  icon = fetchurl {
    url = "https://raw.githubusercontent.com/Spillers-Technology/netviz/v${version}/desktop/build/appicon.png";
    hash = "sha256-z+omjbT/fB4cxzBKraUDxN5SoDMMTY+lExfUKGoukO4=";
  };
  runtimeLibraries = [
    gdk-pixbuf
    glib
    gtk3
    libsoup_3
    webkitgtk_4_1
  ];
in
stdenv.mkDerivation {
  pname = "netviz-bin";
  inherit version;

  src = fetchurl { inherit (source) url hash; };

  nativeBuildInputs = [
    autoPatchelfHook
    wrapGAppsHook3
  ];
  buildInputs = runtimeLibraries;

  dontBuild = true;

  installPhase = ''
    runHook preInstall

    install -Dm755 netviz "$out/bin/netviz"
    install -Dm755 bin/netviz-cli "$out/bin/netviz-cli"
    install -Dm755 bin/netviz-probe "$out/bin/netviz-probe"
    install -Dm755 bin/netviz-server "$out/bin/netviz-server"

    install -Dm444 ${icon} "$out/share/icons/hicolor/512x512/apps/netviz.png"
    install -Dm444 ${./netviz.desktop} "$out/share/applications/netviz.desktop"

    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    test "$("$out/bin/netviz-cli" -version)" = "netviz-cli ${version}"
    runHook postInstallCheck
  '';

  meta = {
    description = "LAN scanner and network visualizer with a 3D topology map";
    homepage = "https://github.com/Spillers-Technology/netviz";
    changelog = "https://github.com/Spillers-Technology/netviz/releases/tag/v${version}";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "netviz";
    platforms = [ "x86_64-linux" ];
  };
}
