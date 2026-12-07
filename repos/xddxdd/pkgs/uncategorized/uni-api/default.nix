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
  version = "1.7.276-unstable-2026-12-07";
  src = fetchFromGitHub {
    owner = "yym68686";
    repo = "uni-api";
    rev = "5b324c38ff7d14cfe56b278b702e4eb7eb189dd2";
    hash = "sha256-lUNY17lKQpXFk3gLOQJRpmv63y6+aFi744EY15AFkZ8=";
  };
  __structuredAttrs = true;
  strictDeps = true;
  cargoHash = "sha256-pXwS1Q2EoBQDGTY6Y8kF5RHOhDJyhY5X7j6g5vgpedk=";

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
