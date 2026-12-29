{
  fetchFromGitHub,
  lib,
  nix-update-script,
  stdenv,

  cargo,
  juceCmakeHook,
  libxi,
  rustPlatform,
  rustc,
  symlinkJoin,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "schrammel-ojd";
  version = "0.9.9-unstable-2026-12-23";
  src = fetchFromGitHub {
    owner = "JanosGit";
    repo = "Schrammel_OJD";
    rev = "ff684b76ca4b7dc9817d71561ebc1a1e2eafbc52";
    sha256 = "sha256-oa3LrDXCESnQFjI8Ui3FtEkDWhKt9g2INJDrH1wFFIA=";
    fetchSubmodules = true;
  };

  nativeBuildInputs = [
    # resvg4juce really wants cargo and rustc binaries to be in the same directory
    (symlinkJoin {
      name = "cargo-rustc";
      paths = [
        cargo
        rustc
      ];
    })
    juceCmakeHook
    rustPlatform.cargoSetupHook
  ];

  cargoRoot = "Ext/Resvg4JUCE/Ext/resvg";
  cargoDeps = rustPlatform.fetchCargoVendor {
    inherit (finalAttrs) src;
    sourceRoot = "source/" + finalAttrs.cargoRoot;
    hash = "sha256-GWdP3R36YGZeu///XEHLuRMT6jqgH5ogWk4/tLzDJY4=";
  };

  buildInputs = [
    libxi
  ];

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--version"
      "branch=develop"
    ];
  };

  meta = {
    description = "Audio plugin model of a modern classic guitar overdrive Pedal";
    homepage = "https://schrammel.io/";
    license = lib.licenses.gpl3Plus;
    platforms = lib.platforms.linux;
    maintainers = [ lib.maintainers.bandithedoge ];
  };
})
