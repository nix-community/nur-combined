{
  lib,
  stdenv,
  fetchFromGitLab,
  testers,
  unstableGitUpdater,
  autoreconfHook,
  glib,
  openssl,
  pkg-config,
}:
stdenv.mkDerivation (finalAttrs: {
  # Belledonne Communications' sofia-sip fork.
  # they stopped tagging releases after 1.13.45bc (2020-11-06)
  pname = "sofia-sip-bc";
  version = "1.13.45bc-unstable-2026-11-24";

  src = fetchFromGitLab {
    domain = "gitlab.linphone.org";
    owner = "BC/public/external";
    repo = "sofia-sip";
    rev = "ef462d86e7b15fd3fe9257fa29e09012c719f01a";
    hash = "sha256-QNBGo7XcuAzfrY8hn5T2BDIoWVufbli/RPEPNtD7UyA=";
  };

  nativeBuildInputs = [
    autoreconfHook
    pkg-config
  ];

  buildInputs = [
    glib
    openssl
  ];

  enableParallelBuilding = true;

  strictDeps = true;

  doCheck = true; # XXX(2025-10-23): checkPhase is a no-op

  passthru = {
    tests.pkg-config = testers.hasPkgConfigModules {
      package = finalAttrs.finalPackage;
      versionCheck = false; # pc version won't match for unstable versions
    };
    updateScript = unstableGitUpdater { };
  };

  meta = {
    description = "Open-source SIP User-Agent library, compliant with the IETF RFC3261 specification";
    homepage = "https://gitlab.linphone.org/BC/public/external/sofia-sip";
    platforms = lib.platforms.unix;
    maintainers = with lib.maintainers; [ colinsane ];
    pkgConfigModules = [
      "sofia-sip-ua"
      "sofia-sip-ua-glib"
    ];
  };
})
