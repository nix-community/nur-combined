{
  lib,
  fetchurl,
  appimageTools,
}:
let
  pname = "deepseek-harness";
  version = "0.4.0-rc.1";
  src = fetchurl {
    url = "https://download.deepseek.com/desktop/dsh-latest-linux-x64.AppImage";
    hash = "sha256-5BQ6lXbTMbATuGtxtWakrHP4+utwXkJebxBZOIIjJPY=";
  };
  contents = appimageTools.extract { inherit pname version src; };
in
appimageTools.wrapType2 {
  inherit pname version src;

  extraInstallCommands = ''
    install -Dm644 ${contents}/${pname}.desktop "$out/share/applications/${pname}.desktop"
    substituteInPlace "$out/share/applications/${pname}.desktop" \
      --replace-fail "Exec=AppRun" "Exec=${pname}"
    cp -r ${contents}/usr/share/icons "$out/share/"
  '';

  meta = {
    description = "DeepSeek Harness desktop application with bundled dsh runtime";
    homepage = "https://www.deepseek.com/";
    license = lib.licenses.unfree;
    platforms = [ "x86_64-linux" ];
    mainProgram = pname;
  };
}
