{
  lib,
  callPackage,
  stdenvNoCC,
  unzip,
}:

let
  sources = callPackage ../../_sources/generated.nix { };
in
stdenvNoCC.mkDerivation {
  pname = "ximosong";
  inherit (sources.ximosongDesktop) version;

  # 桌面 OTF 不随 git 仓库分发，只放在 Releases 里（每个字重约 11 MB）。
  desktopSrc = sources.ximosongDesktop.src;
  inkSrc = sources.ximosongInk.src;

  nativeBuildInputs = [ unzip ];

  unpackPhase = ''
    runHook preUnpack
    unzip -oq "$desktopSrc" '*.otf'
    unzip -oq "$inkSrc" '*.otf'
    runHook postUnpack
  '';

  dontBuild = true;
  dontConfigure = true;

  installPhase = ''
    runHook preInstall
    install -Dm644 -t "$out/share/fonts/opentype/ximosong" \
      XiMoSongSC-*.otf \
      XiMoSongInkSC-*.otf
    runHook postInstall
  '';

  meta = {
    description = "戏墨宋 SC —— 基于思源宋体改造的宋体，四字重 + 水墨标题体两字重";
    longDescription = ''
      戏墨宋 SC (Xi Mo Song SC) 基于思源宋体 CN 改造：中宫收紧 k = 0.09、
      字面缩放 sx = 1.055 / sy = 1.045，不接笔画对比。含 Regular / Medium /
      SemiBold / Heavy 四字重，以及轮廓带水渍边缘的水墨标题体
      XiMoSongInkSC SemiBold / Heavy。
      覆盖 31,058 字形 / 20,992 个基本区汉字，保留 GPOS/GSUB 与竖排 vhea/vmtx 支持。
    '';
    homepage = "https://github.com/okko10086/ximosong";
    license = lib.licenses.ofl;
    platforms = lib.platforms.all;
  };
}
