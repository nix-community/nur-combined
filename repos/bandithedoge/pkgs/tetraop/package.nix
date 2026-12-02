{
  lib,
  stdenv,
  fetchFromGitHub,
  nix-update-script,

  juceCmakeHook,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "tetraop";
  version = "1.0.4-unstable-2026-12-01";
  src = fetchFromGitHub {
    owner = "tiagolr";
    repo = "tetraop";
    rev = "29bbf01ab163e2a48bfecaefc1f61c9694bb87c2";
    hash = "sha256-pKiUTkrQ4vcg2B6xCF9ONXHQhX0wC5q1J01SvNm2j4A=";
    fetchSubmodules = true;
  };

  nativeBuildInputs = [
    juceCmakeHook
  ];

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--version"
      "branch"
    ];
  };

  meta = {
    description = "4OP FM Wavetable Synth";
    homepage = "https://github.com/tiagolr/tetraop";
    license = lib.licenses.gpl3Only;
    maintainers = [ lib.maintainers.bandithedoge ];
    mainProgram = "TetraOP";
    platforms = lib.platforms.linux;
  };
})
