{
  lib,
  stdenv,
  fetchFromGitHub,
}:

stdenv.mkDerivation rec {
  pname = "unself";
  version = "0-unstable-2026-10-31";

  src = fetchFromGitHub {
    owner = "Mava-b";
    repo = "folklore-decomp";
    rev = "main";
    hash = "sha256-7clAsqtASKcfe+717CgLNQ3MwEhdaFTDRxBXX7xVoMY=";
  };

  buildPhase = ''
    g++ -std=c++17 -O2 -I folklore/src/engine folklore/tools/unself_main.cpp folklore/src/engine/engine_self.cpp -o unself
  '';

  installPhase = ''
    install -Dm755 unself $out/bin/unself
  '';

  meta = {
    description = "Decrypt PS3 SELF files to ELF (Folklore's unself)";
    homepage = "https://github.com/Mava-b/folklore-decomp";
    license = lib.licenses.mit;
    mainProgram = "unself";
    platforms = lib.platforms.unix;
  };
}
