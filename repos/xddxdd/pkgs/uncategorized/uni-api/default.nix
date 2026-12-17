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
  version = "1.7.276-unstable-2026-12-17";
  src = fetchFromGitHub {
    owner = "yym68686";
    repo = "uni-api";
    rev = "af1e5053400c972dc6ddc350fdbfa9c9a4a647e9";
    hash = "sha256-PNFcpWxygOMTTBxD7CHkwfvXoCKS6/AM6yabx/mkBeE=";
  };
  __structuredAttrs = true;
  strictDeps = true;
  cargoHash = "sha256-SyK2M1HmeYJSmlLSqCoGpwSQSPhIJ3NlGOTbG2WoPQ8=";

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
