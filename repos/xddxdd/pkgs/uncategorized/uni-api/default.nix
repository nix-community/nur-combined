{
  fetchFromGitHub,
  lib,
  nix-update-script,
  pkg-config,
  rustPlatform,
  sqlite,
  zstd,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "uni-api";
  version = "1.7.276-unstable-2026-12-23";
  src = fetchFromGitHub {
    owner = "yym68686";
    repo = "uni-api";
    rev = "752db05190f9ffaa49e483e8fa48cf44c3108b7a";
    hash = "sha256-MxTCaq7Mc6gDf3bKMI2vBwZg4B5EXxqCw8JzCo4sYY0=";
  };
  __structuredAttrs = true;
  strictDeps = true;
  cargoHash = "sha256-QcbN2uJVQvEzPniouNei+ZeMw6pl3p5uze++ocKUC9A=";

  nativeBuildInputs = [ pkg-config ];

  buildInputs = [
    sqlite
    zstd
  ];

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--version"
      "branch"
    ];
  };
  meta = {
    maintainers = with lib.maintainers; [ xddxdd ];
    description = "Unifies the management of LLM APIs across multiple backend services";
    homepage = "https://github.com/yym68686/uni-api";
    license = lib.licenses.unfree;
    mainProgram = "uni-api-front";
  };
})
