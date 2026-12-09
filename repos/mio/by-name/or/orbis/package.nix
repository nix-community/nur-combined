{
  lib,
  rustPlatform,
  fetchFromGitHub,
  nix-update-script,
}:

rustPlatform.buildRustPackage {
  pname = "orbis";
  version = "0.6.0";

  src = fetchFromGitHub {
    owner = "Antti";
    repo = "orbis";
    tag = "v0.6.0";
    hash = "sha256-H3sTvIWky2azP8r60rolPbyCfP78IHVhI/wBhUIJI6k=";
  };

  cargoHash = "sha256-G+lmXWrZoxyzaRpUnaGjeo8uoBDt1EPW7qExfL+ndDM=";
  cargoBuildFlags = [
    "-p"
    "orbis-cli"
  ];
  # The Nix build sandbox returns EILSEQ when these tests spawn the CLI with
  # non-UTF-8 path arguments; the remaining CLI tests run normally.
  cargoTestFlags = [
    "-p"
    "orbis-cli"
    "--"
    "--skip"
    "json_handles_non_utf8_input_paths_without_panicking"
    "--skip"
    "verification_and_resume_reject_lossy_filename_collisions"
  ];

  doInstallCheck = true;
  installCheckPhase = ''
    "$out/bin/orbis" --help | grep -F 'Usage: orbis'
  '';

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "CLI for inspecting, verifying, and extracting PlayStation 4 packages";
    homepage = "https://github.com/Antti/orbis";
    license = with lib.licenses; [
      mit
      asl20
    ];
    platforms = lib.platforms.unix;
    mainProgram = "orbis";
  };
}
