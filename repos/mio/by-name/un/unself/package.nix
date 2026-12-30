{
  lib,
  stdenv,
  fetchFromGitHub,
  nix-update-script,
}:

stdenv.mkDerivation rec {
  pname = "unself";
  version = "0.65-unstable-2026-11-30";

  src = fetchFromGitHub {
    owner = "Mava-b";
    repo = "folklore-decomp";
    rev = "91ecf77bb6386840fa7a463020a7a1ddc2e3147a";
    hash = "sha256-7clAsqtASKcfe+717CgLNQ3MwEhdaFTDRxBXX7xVoMY=";
  };

  buildPhase = ''
    g++ -std=c++17 -O2 -I folklore/src/engine folklore/tools/unself_main.cpp folklore/src/engine/engine_self.cpp -o unself
  '';

  installPhase = ''
    install -Dm755 unself $out/bin/unself
  '';

  passthru.updateScript = nix-update-script {
    attrPath = "unself";
    extraArgs = [ "--version=branch=main" ];
  };

  meta = {
    description = "Decrypt PS3 SELF files to ELF (Folklore's unself)";
    homepage = "https://github.com/Mava-b/folklore-decomp";
    license = lib.licenses.mit;
    mainProgram = "unself";
    platforms = lib.platforms.unix;
  };
}
