{
  lib,
  stdenv,
  azahar,
  ffmpeg_7-headless,
  fetchFromGitHub,
}:

(azahar.override { ffmpeg_6-headless = ffmpeg_7-headless; }).overrideAttrs (
  final: prev: {
    pname = "azahar";
    version = "2127.1-unstable-2026-11-29";
    src = fetchFromGitHub {
      owner = "azahar-emu";
      repo = "azahar";
      rev = "3625aa0046807c877a232e9d61a62941009f1a63";
      hash = "sha256-Aej86CeOFT/wxa3H0gSVQChALqmA4lx4Ms/hjVdyQAs=";
      fetchSubmodules = true;
    };

    meta = prev.meta // {
      description = prev.meta.description + " (master branch)";
      platforms = lib.platforms.aarch64 ++ lib.platforms.x86_64;
    };
  }
)
