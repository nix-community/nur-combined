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
  version = "1.7.276-unstable-2026-12-13";
  src = fetchFromGitHub {
    owner = "yym68686";
    repo = "uni-api";
    rev = "e913d817593f6034a0a3144e81be3e7afdaf1f7b";
    hash = "sha256-ZDUawFsKi7LwQzKOMu3oFdrhuXafui4WQevvh6rejqM=";
  };
  __structuredAttrs = true;
  strictDeps = true;
  cargoHash = "sha256-xg4oKeowEg45UpJ7NFurLlPcqVrgY4LpZ4Lvzt9ZtHE=";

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
