{
  gitUpdater,
  fetchFromGitHub,
  lib,
  qrtr,
  stdenv,
  xz,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "pd-mapper";
  version = "1.2";

  src = fetchFromGitHub {
    owner = "linux-msm";
    repo = "pd-mapper";
    tag = "v${finalAttrs.version}";
    hash = "sha256-ThftrHet71P0Z4DTB/dYAMoeCEWzsESpTYLWvl/7kDU=";
  };

  buildInputs = [
    qrtr
    xz
  ];
  installFlags = [ "prefix=$(out)" ];

  passthru.updateScript = gitUpdater {
    rev-prefix = "v";
  };

  meta = {
    description = "Qualcomm protection-domain mapper";
    homepage = "https://github.com/linux-msm/pd-mapper";
    license = lib.licenses.bsd3;
    platforms = lib.platforms.aarch64;
    mainProgram = "pd-mapper";
  };
})
