{
  lib,
  fetchFromGitHub,
  git,
  nix,
  nix-update,
  python3,
  pkgsCross,
  writeShellApplication,
}:

let
  mingw = pkgsCross.mingw-msvcrt-x86_64.appendOverlays [
    (_: _: { threads = null; })
  ];
in
mingw.rustPlatform.buildRustPackage {
  pname = "victory-xmem";
  version = "0.1.0-unstable-2026-12-04";

  src = fetchFromGitHub {
    owner = "lobomfz";
    repo = "VIctory-xmem";
    rev = "0fd7614bf0b5507e4d0dfb98b73cf8036b3ff641";
    hash = "sha256-jrCehWtBsjhD0uItP9E++BmXV7VZ6CGnv4KvtVWTwiU=";
  };

  cargoHash = "sha256-jg0xvYEsesacLXQyOlCWryRhEAORv+4aqaVnboUXFVc=";

  cargoBuildFlags = [
    "-p"
    "victory"
  ];

  doCheck = false;

  env.VICTORY_BUILD = "0fd7614";

  passthru.updateScript = writeShellApplication {
    name = "update-victory-xmem";
    runtimeInputs = [
      git
      nix
      nix-update
      python3
    ];
    text = ''
      python ${./update.py} "$@"
    '';
  };

  meta = {
    description = "Windows command-line tools for VIctory xmem";
    homepage = "https://github.com/lobomfz/VIctory-xmem";
    license = lib.licenses.gpl3Plus;
    mainProgram = "victory.exe";
    platforms = [ "x86_64-windows" ];
  };
}
