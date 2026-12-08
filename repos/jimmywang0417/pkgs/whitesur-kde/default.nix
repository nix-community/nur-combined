{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
}:
let
  themeId = "WhiteSur";
  themeDir = "share/aurorae/themes/${themeId}";
  wallpaperDir = "share/wallpapers/${themeId}";
  lightImage = "contents/images/3840x2160.jpg";
  darkImage = "contents/images_dark/3840x2160.jpg";
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "whitesur-kde";
  version = "0-unstable-2026-08-07";

  # Wallpaper and Aurorae decoration come from one default-branch checkout.
  # The daily github-rev updater rewrites this single rev and hash together.
  src = fetchFromGitHub {
    owner = "vinceliuice";
    repo = "WhiteSur-kde";
    rev = "cf4df59ce91004f7ea39358b1b8ff917d5c329f7";
    hash = "sha256-Fi2zffRhTPd07jTe3YgGkgFK4wjPv+Vq0iljWxLQDBU=";
  };

  dontUnpack = true;
  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall
    theme="$out/${themeDir}"
    wallpaper="$out/${wallpaperDir}"
    mkdir -p "$theme" "$(dirname "$wallpaper")"
    if [[ -d "''${src}/aurorae/WhiteSur" ]]; then
      cp -a "''${src}/aurorae/WhiteSur/." "$theme/"
    else
      cp "''${src}/aurorae/main/WhiteSur/decoration.svg" "$theme/decoration.svg"
      cp "''${src}/aurorae/common/assets/"*.svg "$theme/"
      cp "''${src}/aurorae/metadata.desktop" "''${src}/aurorae/metadata.json" "$theme/"
      cp "''${src}/aurorae/main/WhiteSurrc" "$theme/WhiteSurrc"
    fi
    cp -a "''${src}/wallpaper/WhiteSur" "$wallpaper"
    test -f "$theme/decoration.svg"
    test -f "$wallpaper/${lightImage}"
    test -f "$wallpaper/${darkImage}"
    runHook postInstall
  '';

  passthru =
    let
      out = finalAttrs.finalPackage;
      wallpaperPath = "${out}/${wallpaperDir}";
    in
    {
      decoration = {
        name = "__aurorae__svg__${themeId}";
        path = "${out}/${themeDir}";
      };
      wallpaper = {
        path = wallpaperPath;
        light = "${wallpaperPath}/${lightImage}";
        dark = "${wallpaperPath}/${darkImage}";
      };
    };

  meta = {
    description = "WhiteSur KDE Aurorae decoration and wallpaper";
    homepage = "https://github.com/vinceliuice/WhiteSur-kde";
    license = with lib.licenses; [
      gpl3Only
      cc-by-sa-40
    ];
    platforms = lib.platforms.all;
  };
})
