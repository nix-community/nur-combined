{
  # keep-sorted start
  fetchFromTangled,
  git,
  lib,
  makeWrapper,
  rustPlatform,
  # keep-sorted end
}: let
  inherit (lib) makeBinPath;
in
  rustPlatform.buildRustPackage (finalAttrs: {
    pname = "flakesake";
    version = "26.12.1";

    src = fetchFromTangled {
      did = "did:plc:2wjgdwyipl6kplv3mc6xl24p";
      tag = "v${finalAttrs.version}";
      hash = "sha256-a/NcLI7kL5u73yOJo81QNuvcYqRL52gV5m4qB6XL1j0=";
    };

    cargoHash = "sha256-OduqWdHrZTNTgagKN6rXnyCkueA8DMIGEjv4t08IKZ0=";

    # Fat LTO and one codegen unit trade build time for runtime speed; upstream
    # sets no release profile.
    env = {
      # keep-sorted start
      CARGO_PROFILE_RELEASE_CODEGEN_UNITS = "1";
      CARGO_PROFILE_RELEASE_LTO = "fat";
      # keep-sorted end
    };

    nativeBuildInputs = [makeWrapper];

    # Tests that need Nix skip themselves when it is missing, as in the sandbox.
    nativeCheckInputs = [git];

    # Nix comes from the caller's PATH, so it matches the Nix that reads the flake.
    postInstall = ''
      wrapProgram $out/bin/flakesake \
        --suffix PATH : ${makeBinPath [git]}
    '';

    doInstallCheck = true;
    installCheckPhase = ''
      runHook preInstallCheck
      $out/bin/flakesake --version | grep -F ${finalAttrs.version}
      runHook postInstallCheck
    '';

    meta = with lib; {
      # keep-sorted start
      description = "Find files in a Git working tree that its flake cannot see";
      homepage = "https://tangled.org/klastriz.com/flakesake";
      license = licenses.mit;
      mainProgram = "flakesake";
      platforms = platforms.unix;
      # keep-sorted end
    };
  })
