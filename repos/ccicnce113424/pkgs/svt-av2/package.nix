{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  pkg-config,
  ninja,
  yasm,
  nix-update-script,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "svt-av2";
  version = "0.1";

  src = fetchFromGitHub {
    owner = "AOMediaCodec";
    repo = "SVT-AV2";
    tag = "v${finalAttrs.version}";
    hash = "sha256-T5RKelL4CTluB0LPw398c7ZgNf9ZOa1TVwC2Uyphz+s=";
  };

  outputs = [
    "out"
    "dev"
  ];

  strictDeps = true;
  __structuredAttrs = true;

  cmakeBuildType = "Release";

  nativeBuildInputs = [
    cmake
    pkg-config
    ninja
  ]
  ++ lib.optionals stdenv.hostPlatform.isx86_64 [
    yasm
  ];

  preConfigure = ''
    prependToVar cmakeFlags "-DCMAKE_C_COMPILER_AR=$(command -v $AR)"
    prependToVar cmakeFlags "-DCMAKE_C_COMPILER_RANLIB=$(command -v $RANLIB)"
    prependToVar cmakeFlags "-DCMAKE_CXX_COMPILER_AR=$(command -v $AR)"
    prependToVar cmakeFlags "-DCMAKE_CXX_COMPILER_RANLIB=$(command -v $RANLIB)"
  '';

  passthru.updateScript = nix-update-script { };

  meta = {
    homepage = "https://github.com/AOMediaCodec/SVT-AV2";
    description = "Scalable Video Technology AV2 Encoder";

    license = with lib.licenses; [
      aom
      bsd3
    ];
    platforms = lib.platforms.unix;
    maintainers = with lib.maintainers; [
      ccicnce113424
    ];
    mainProgram = "svtav2";
  };
})
