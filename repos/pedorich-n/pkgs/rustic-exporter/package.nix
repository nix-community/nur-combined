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
  version = "0.1.0-rc.13";

  src = fetchFromGitHub {
    owner = "timtorChen";
    repo = "rustic-exporter";
    rev = "v${finalAttrs.version}";
    sha256 = "sha256-Aon6KQUMNsHlTz/yEMqxAkcDi1g34zX/NQr4cF70buY=";
  };

  cargoHash = "sha256-RmRbO54su4xu9vx4PMnBY7OQm1jhYrENNrzzgeKbLUs=";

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
