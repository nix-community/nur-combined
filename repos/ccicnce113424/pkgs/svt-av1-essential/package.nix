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
  ffmpeg,
  ffms,
  nix-update-script,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "svt-av1-essential";
  version = "4.3.1-fgs_hotfix-Essential";

  src = fetchFromGitHub {
    owner = "nekotrix";
    repo = "svt-av1-essential";
    tag = "v${finalAttrs.version}";
    hash = "sha256-INiyAFBtPIcrE8uIIlYNkgc51WEUw7RrB2otlBWNhME=";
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
    (lib.cmakeBool "USE_FFMS2" true)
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
    ffmpeg
    ffms
  ];

  preConfigure = ''
    prependToVar cmakeFlags "-DCMAKE_C_COMPILER_AR=$(command -v $AR)"
    prependToVar cmakeFlags "-DCMAKE_C_COMPILER_RANLIB=$(command -v $RANLIB)"
    prependToVar cmakeFlags "-DCMAKE_CXX_COMPILER_AR=$(command -v $AR)"
    prependToVar cmakeFlags "-DCMAKE_CXX_COMPILER_RANLIB=$(command -v $RANLIB)"
  '';

  passthru.updateScript = nix-update-script { };

  meta = {
    homepage = "https://github.com/nekotrix/SVT-AV1-Essential";
    description = "Scalable Video Technology AV1 Encoder and Decoder";

    license = with lib.licenses; [
      aom
      bsd3
    ];
    platforms = lib.platforms.unix;
    maintainers = with lib.maintainers; [
      ccicnce113424
      claraphyll
    ];
    mainProgram = "SvtAv1EncApp";
  };
})
