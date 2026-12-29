# TODO: figure out plugin scanning with carla
{
  fetchFromGitHub,
  lib,
  nix-update-script,
  stdenv,

  libGL,
  libx11,
  libxcursor,
  libxext,
  pkg-config,
}:
stdenv.mkDerivation {
  pname = "ildaeil";
  version = "1.3-unstable-2026-12-25";
  src = fetchFromGitHub {
    owner = "DISTRHO";
    repo = "Ildaeil";
    rev = "c5f94dcab7fe4e246f71c1488efaad025a354817";
    hash = "sha256-E7jkcqucooss6npTQFYZhXUwf7yksnBoLhWhq+NxOko=";
    fetchSubmodules = true;
  };

  nativeBuildInputs = [
    pkg-config
  ];

  buildInputs = [
    libGL
    libx11
    libxcursor
    libxext
  ];

  prePatch = ''
    patchShebangs ./dpf/utils/generate-ttl.sh
  '';

  enableParallelBuilding = true;

  makeFlags = [ "PREFIX=$(out)" ];

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--version"
      "branch"
    ];
  };

  meta = {
    description = "mini-plugin host as plugin";
    homepage = "https://github.com/DISTRHO/Ildaeil";
    license = lib.licenses.gpl2;
    platforms = lib.platforms.linux;
    mainProgram = "Ildaeil";
    maintainers = [ lib.maintainers.bandithedoge ];
  };
}
