{
  fetchFromGitHub,
  lib,
  nix-update-script,
  stdenv,
  cmake,
  metee,
  udev,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "igsc";
  version = "1.4.2";
  src = fetchFromGitHub {
    owner = "intel";
    repo = "igsc";
    tag = "V${finalAttrs.version}";
    hash = "sha256-epi65TcZ+1P3bDR9Rs7zh2nPG5rxclG13wl1Z0oUKOQ=";
  };
  __structuredAttrs = true;
  strictDeps = true;
  buildInputs = [
    metee
    udev
  ];
  nativeBuildInputs = [ cmake ];

  cmakeFlags = [
    (lib.cmakeFeature "ETEE_LIB_PATH" "${metee}/lib")
    (lib.cmakeFeature "ETEE_HEADER_PATH" "${metee}/include")
  ];

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--version-regex"
      "^V([0-9.]+)$"
    ];
  };
  meta = {
    mainProgram = "igsc";
    maintainers = with lib.maintainers; [ xddxdd ];
    description = "Intel graphics system controller firmware update library";
    homepage = "https://github.com/intel/igsc";
    license = lib.licenses.asl20;
    changelog = "https://github.com/intel/igsc/releases/tag/V${finalAttrs.version}";
    platforms = lib.platforms.linux;
  };
})
