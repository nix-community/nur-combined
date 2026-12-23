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
  version = "1.7.276-unstable-2026-12-22";
  src = fetchFromGitHub {
    owner = "yym68686";
    repo = "uni-api";
    rev = "9463e6ab8c58d34ba4e5a01ba39dbb743a242bfc";
    hash = "sha256-WZXiUP93wTXQc/XT1vI4OjFClFVgUeEAD4oxREn0HsY=";
  };
  __structuredAttrs = true;
  strictDeps = true;
  cargoHash = "sha256-Wg4sfFLsUSuXoKVownEcwczj5woF5Q9k0v3oXlskKj8=";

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
