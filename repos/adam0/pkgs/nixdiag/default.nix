{
  # keep-sorted start
  fetchFromTangled,
  lib,
  rustPlatform,
  # keep-sorted end
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "nixdiag";
  version = "26.12.2";

  src = fetchFromTangled {
    did = "did:plc:gbkdh66er6cv7zfljrxuafzh";
    tag = "v${finalAttrs.version}";
    hash = "sha256-MEK5NWbao4d05PRPDPFj7QPR0qHux5aqBN817yWg89A=";
  };

  cargoHash = "sha256-keOL+SfVt8AdOd76/03wIo8sG5nf427JZhhJ64ndksI=";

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
    $out/bin/nixdiag --version | grep -F ${finalAttrs.version}
    runHook postInstallCheck
  '';

  meta = with lib; {
    # keep-sorted start
    description = "Read-only health checks for NixOS systems";
    homepage = "https://tangled.org/klastriz.com/nixdiag";
    license = licenses.mit;
    mainProgram = "nixdiag";
    platforms = platforms.linux;
    # keep-sorted end
  };
})
