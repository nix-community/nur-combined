{
  lib,
  fetchurl,
  fetchzip,
  appimageTools,
  makeWrapper,
  librsvg,
  unzip,
  enableOpenWallpaperEngine ? false,
}:
let
  pname = "waywallen";
  version = "0.7.2";
  openWallpaperEngineVersion = "0.4.3";

  src = fetchurl {
    url = "https://github.com/waywallen/waywallen/releases/download/v${version}/waywallen-${version}-x86_64.AppImage";
    hash = "sha256-V2mE8IHeybmQEQxvV3q0prDig17UBYzHzSX0dPjDczg=";
  };

  layerShell = fetchzip {
    url = "https://github.com/waywallen/waywallen-display/releases/download/v0.4.10/waywallen-layer-shell-0.4.10-x86_64.tar.gz";
    hash = "sha256-MRMnNttQXlKItlYBEMlET1vHEwEZh32QPzE8aToPqhw=";
    stripRoot = false;
  };

  openWallpaperEngine =
    if enableOpenWallpaperEngine then
      fetchurl {
        url = "https://github.com/waywallen/open-wallpaper-engine/releases/download/v${openWallpaperEngineVersion}/open-wallpaper-engine-${openWallpaperEngineVersion}-linux-x86_64.zip";
        hash = "sha256-/26FzKWazReAtOG/7M2UXiX36kSI+FGPtiAcic0aTsk=";
      }
    else
      null;

  contents = appimageTools.extract {
    inherit pname version src;
    postExtract = ''
      ${librsvg}/bin/rsvg-convert -w 128 -h 128 \
        "$out/usr/share/icons/hicolor/scalable/apps/org.waywallen.waywallen.svg" \
        -o "$out/usr/share/icons/org.waywallen.waywallen"
      ${lib.optionalString enableOpenWallpaperEngine ''
        install -d "$out/usr/share/waywallen/plugins/org.waywallen.open-wallpaper-engine"
        ${unzip}/bin/unzip -q ${openWallpaperEngine} \
          -d "$out/usr/share/waywallen/plugins/org.waywallen.open-wallpaper-engine"
        test -f "$out/usr/share/waywallen/plugins/org.waywallen.open-wallpaper-engine/plugin.toml"
      ''}
    '';
  };
in
appimageTools.wrapAppImage {
  inherit
    pname
    version
    src
    contents
    ;

  nativeBuildInputs = [ makeWrapper ];

  extraInstallCommands = ''
    install -Dm755 ${layerShell}/waywallen-layer-shell-0.4.10-x86_64/waywallen-layer-shell \
      "$out/bin/waywallen-layer-shell"
    wrapProgram "$out/bin/waywallen" --prefix PATH : "$out/bin"
  '';

  meta = {
    description = "Dynamic wallpaper manager for Linux with Vulkan video decoding";
    homepage = "https://github.com/waywallen/waywallen";
    license = lib.licenses.mit;
    platforms = [ "x86_64-linux" ];
    mainProgram = "waywallen";
  };
}
