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
  version = "1.7.276-unstable-2026-12-27";
  src = fetchFromGitHub {
    owner = "yym68686";
    repo = "uni-api";
    rev = "3e42cca131c5b5ec4f09917f6f7ec1189ceb6819";
    hash = "sha256-Q35+XDlhFNaTQd5kEc+bR4xWiYGE/YKShVyudXxvwwY=";
  };
  __structuredAttrs = true;
  strictDeps = true;
  cargoHash = "sha256-e6SQEVgKVG6nmKDvcNLpOyFvGXPtA5EoJLc/wW7w780=";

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
