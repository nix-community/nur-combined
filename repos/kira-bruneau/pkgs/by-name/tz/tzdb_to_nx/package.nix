{
  stdenv,
  lib,
  fetchFromGitea,
  cmake,
  ninja,
  tzdata,
  unstableGitUpdater,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "tzdb_to_nx";
  version = "0-unstable-2026-12-05";

  src = fetchFromGitea {
    domain = "git.eden-emu.dev";
    owner = "eden-emu";
    repo = "tzdb_to_nx";
    rev = "c97ec7f4e6164b21d752939f33f337acb74db0fa";
    hash = "sha256-HcFVuMofmMCUVvSV5gQ1n1R/4udKNWimxFhXSFov9lU=";
  };

  nativeBuildInputs = [
    cmake
    ninja
  ];

  cmakeFlags = [
    (lib.cmakeFeature "TZDB2NX_ZONEINFO_DIR" "${tzdata}/share/zoneinfo")
    (lib.cmakeFeature "TZDB2NX_VERSION" tzdata.version)
  ];

  ninjaFlags = [ "x80e" ];

  installPhase = ''
    runHook preInstall

    cp -r src/tzdb/nx $out

    runHook postInstall
  '';

  passthru.updateScript = unstableGitUpdater { hardcodeZeroVersion = true; };

  meta = {
    description = "RFC 8536 time zone data converted to the Nintendo Switch format";
    homepage = "https://git.crueter.xyz/misc/tzdb_to_nx";
    maintainers = with lib.maintainers; [ marcin-serwin ];
    license = with lib.licenses; [
      # Converter
      mit

      # Data
      publicDomain
    ];
    platforms = lib.platforms.all;
  };
})
