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
  version = "1.7.276-unstable-2026-12-16";
  src = fetchFromGitHub {
    owner = "yym68686";
    repo = "uni-api";
    rev = "1a85c05c1b3c0f8f782d74383c0fcdf6e1c017b1";
    hash = "sha256-/8PeF/TS/lXMbvmezyVaNc2U2UlZCmJ+E++e9AWq06c=";
  };
  __structuredAttrs = true;
  strictDeps = true;
  cargoHash = "sha256-adkvvvqsAmkFnfbe+7OdS2Zf0TNR/IIL/nK5aNMwEP8=";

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
