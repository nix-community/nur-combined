{
  stdenv,
  fetchurl,
  lib,
  pkgs,
  fetchFromGitHub,
  buildGoModule,
}:
buildGoModule rec {
  pname = "kuiper";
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
    libxkbcommon
  ];

  nativeBuildInputs = with pkgs; [pkg-config makeWrapper];

  subPackages = ["."];

  src = fetchFromGitHub {
    owner = "make-42";
    repo = "kuiper";
    rev = "83e00a8ffe3fe6ffdb8b8b5cf0c164ff3a057a56";
    hash = "sha256-u2RXaGTys7CwoNl/AkxvGbfbRok/ZvLDslN6hVNrR2I=";
  };

  vendorHash = null;

  meta = with lib; {
    description = "Controlling your mouse with your keyboard";
    homepage = "https://github.com/make-42/kuiper";
    license = licenses.gpl3;
    maintainers = [];
    platforms = platforms.linux;
  };

  postInstall = ''
    wrapProgram "$out/bin/kuiper" \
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
  '';
}
