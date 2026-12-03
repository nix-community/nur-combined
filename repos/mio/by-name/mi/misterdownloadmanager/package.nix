{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  git,
  cmake,
  openssl,
  apple-sdk,
  zstd,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "misterdownloadmanager";
  version = "0.5.2-unstable-2026-12-03";

  src = fetchFromGitHub {
    owner = "anefzaoui";
    repo = "misterdownloadmanager";
    rev = "7cc2ebed9481be2db68bc2264b4f992735b1c044";
    hash = "sha256-UE1fkXm5PtNAPTh5A4iL22OncJXRyz+0/l5V78pCTzc=";
  };

  cargoLock = {
    lockFile = "${finalAttrs.src}/Cargo.lock";
    allowBuiltinFetchGit = true;
  };

  cargoBuildFlags = [
    "-p"
    "mdm-app"
  ];
  cargoInstallFlags = [
    "-p"
    "mdm-app"
  ];

  nativeBuildInputs = [
    pkg-config
    git
    cmake
  ];

  preBuild = "unset AWS_LC_SYS_USE_SYSTEM";
  doCheck = false;
  buildInputs = [
    openssl
    apple-sdk
    zstd
  ];

  meta = {
    description = "Desktop download manager";
    homepage = "https://github.com/anefzaoui/misterdownloadmanager";
    license = lib.licenses.gpl3Plus;
    mainProgram = "misterdownloadmanager";
    platforms = lib.platforms.darwin;
  };
})
