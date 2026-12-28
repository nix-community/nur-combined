{
  # keep-sorted start
  fetchFromGitHub,
  lib,
  rustPlatform,
  # keep-sorted end
}:
rustPlatform.buildRustPackage {
  pname = "uptrail";
  version = "0.1.0-unstable-2026-12-25";

  src = fetchFromGitHub {
    owner = "smallv-aaron";
    repo = "uptrail";
    rev = "975d9aaf22c8cf9c528c80c7565135c19cb19254";
    hash = "sha256-uunFculaJ1eHpCVGSvv4gIpAl0oWhQx2GEd+4Eqfrog=";
  };

  cargoHash = "sha256-/BmLhb4gbSHmZRoHWVHUhWSjzEdSaKEvlw0SpDZp1IU=";

  # Fat LTO and one codegen unit trade build time for runtime speed; upstream
  # sets no release profile.
  env = {
    # keep-sorted start
    CARGO_PROFILE_RELEASE_CODEGEN_UNITS = "1";
    CARGO_PROFILE_RELEASE_LTO = "fat";
    # keep-sorted end
  };

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    $out/bin/uptrail --help > /dev/null
    runHook postInstallCheck
  '';

  meta = with lib; {
    # keep-sorted start
    description = "Report when the upstream fixes that workarounds wait on have arrived";
    homepage = "https://github.com/smallv-aaron/uptrail";
    license = licenses.mit;
    mainProgram = "uptrail";
    platforms = platforms.unix;
    # keep-sorted end
  };
}
