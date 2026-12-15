{
  appimageTools,
  fetchurl,
  lib,
}:
let
  pname = "token-monitor";
  inherit (import ./sources.nix) version hash;
  src = fetchurl {
    url = "https://github.com/Javis603/token-monitor/releases/download/v${version}/Token-Monitor-${version}.AppImage";
    inherit hash;
  };
  contents = appimageTools.extract { inherit pname version src; };
in
appimageTools.wrapAppImage {
  inherit pname version;
  src = contents;
  passthru = { inherit src contents; };

  # AppRun checks Electron sandbox availability with unshare.
  extraPkgs = pkgs: [ pkgs.util-linux ];
  extraInstallCommands = ''
    mkdir -p "$out/share/applications"
    substitute "${contents}/token-monitor.desktop" "$out/share/applications/token-monitor.desktop" \
      --replace-fail 'Exec=AppRun --no-sandbox %U' 'Exec=token-monitor %U'
    install -Dm644 "${contents}/usr/share/icons/hicolor/1024x1024/apps/token-monitor.png" \
      "$out/share/icons/hicolor/1024x1024/apps/token-monitor.png"
  '';

  meta = {
    description = "Desktop monitor for AI token usage, costs, and limits";
    homepage = "https://github.com/Javis603/token-monitor";
    license = lib.licenses.mit;
    platforms = [ "x86_64-linux" ];
    mainProgram = "token-monitor";
  };
}
