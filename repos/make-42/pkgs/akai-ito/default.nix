{
  stdenv,
  fetchurl,
  lib,
  pkgs,
  fetchFromGitHub,
  buildGoModule,
  makeDesktopItem,
}:
buildGoModule
rec {
  pname = "akai-ito";
  version = "0.0.1";

  buildInputs = with pkgs; [
    gcc
    go
    glfw
    pkg-config
    libx11.dev
    libxrandr.dev
    libxcursor.dev
    libxinerama.dev
    libxi.dev
    libxxf86vm.dev
    libglvnd
  ];

  nativeBuildInputs = with pkgs; [pkg-config makeWrapper];

  subPackages = ["."];

  src = fetchFromGitHub {
    owner = "make-42";
    repo = "akai-ito";
    rev = "88ba363df1129e4bb661c5bf66cf92a58d3572ce";
    hash = "sha256-/sYzn5ODs2uP8ssdLDDyYYoah+7tHFBuHpJ+cpFIW3c=";
  };

  vendorHash = null;

  meta = with lib; {
    description = "akai-ito.";
    homepage = "https://github.com/make-42/akai-ito";
    license = licenses.gpl3;
    maintainers = [];
    platforms = platforms.linux;
  };

  postInstall = ''
    wrapProgram "$out/bin/akai-ito" \
    --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [
      pkgs.glfw
      pkgs.pkg-config
      pkgs.libx11.dev
      pkgs.libxrandr.dev
      pkgs.libxcursor.dev
      pkgs.libxinerama.dev
      pkgs.libxi.dev
      pkgs.libxxf86vm.dev
      pkgs.libxkbcommon
      pkgs.libglvnd
    ]}
    #install -Dm644 $src/icons/assets/icon.svg $out/share/icons/hicolor/scalable/apps/akai-ito.svg
    #install -Dm644 $src/xyosc.desktop $out/share/applications/akai-ito.desktop
  '';
}
