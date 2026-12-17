{
  rustPlatform,
  fetchFromGitHub,
  nix-update-script,
  pkg-config,
  zstd,
  aws-lc,
  lib,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "rustic-exporter";
  version = "0.1.0-rc.14";

  src = fetchFromGitHub {
    owner = "timtorChen";
    repo = "rustic-exporter";
    rev = "v${finalAttrs.version}";
    sha256 = "sha256-T+KXmQ5Q1hcUAhZbGCP1M21MJ8UA/wUy2otOFhidNnY=";
  };

  cargoHash = "sha256-+qxD1nG5f8SSd4nZy6S9XIP1BHbL1CdlQkDgu3aLTZk=";

  nativeBuildInputs = [ pkg-config ];

  buildInputs = [
    zstd
    aws-lc
  ];

  passthru = {
    updateScript = nix-update-script {
      extraArgs = [
        "--flake"
        "--version=unstable"
      ];
    };
  };

  meta = with lib; {
    mainProgram = "rustic-exporter";
    description = "Prometheus exporter for rustic/restic backup";
    homepage = "https://github.com/timtorChen/rustic-exporter";
    changelog = "https://github.com/timtorChen/rustic-exporter/releases/tag/v${finalAttrs.version}";
    license = licenses.mit;
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
  };

})
