{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  pkg-config,
  ninja,
  yasm,
  libdovi,
  hdr10plus,
  nix-update-script,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "svt-av1-5fish";
  version = "4.3.270103";

  src = fetchFromGitHub {
    owner = "5fish";
    repo = "SVT-AV1";
    tag = "v${finalAttrs.version}";
    hash = "sha256-p3brId+g+MZI+z6mMqUZ6B/i7CqVtRSkKynpK+XX+nY=";
  };

  outputs = [
    "out"
    "dev"
  ];

  strictDeps = true;
  __structuredAttrs = true;

  cmakeBuildType = "Release";

  cmakeFlags = [
    (lib.cmakeBool "LIBDOVI_FOUND" true)
    (lib.cmakeBool "LIBHDR10PLUS_RS_FOUND" true)
  ];

  nativeBuildInputs = [
    cmake
    pkg-config
    ninja
  ]
  ++ lib.optionals stdenv.hostPlatform.isx86_64 [
    yasm
  ];

  buildInputs = [
    libdovi
    hdr10plus
  ];

  preConfigure = ''
    prependToVar cmakeFlags "-DCMAKE_C_COMPILER_AR=$(command -v $AR)"
    prependToVar cmakeFlags "-DCMAKE_C_COMPILER_RANLIB=$(command -v $RANLIB)"
    prependToVar cmakeFlags "-DCMAKE_CXX_COMPILER_AR=$(command -v $AR)"
    prependToVar cmakeFlags "-DCMAKE_CXX_COMPILER_RANLIB=$(command -v $RANLIB)"
  '';

  passthru.updateScript = nix-update-script { };

  meta = {
    homepage = "https://github.com/5fish/SVT-AV1";
    description = "Scalable Video Technology AV1 Encoder and Decoder";

    license = with lib.licenses; [
      aom
      bsd3
      gpl3Plus
    ];
    platforms = lib.platforms.unix;
    maintainers = with lib.maintainers; [
      ccicnce113424
    ];
    mainProgram = "SvtAv1EncApp";
  };
})
