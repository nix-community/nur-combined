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
    rev = "f720e695f9c17222670efce0c051788977abb683";
    hash = "sha256-Iqk6fx/qulBwAJyFWfwp7Lvuo6AEH2EzHFTgwOShxnw=";
  };
  __structuredAttrs = true;
  strictDeps = true;
  cargoHash = "sha256-sm2mjFVFBVRfxD4m7e3WXi1hetvX/xQOPFFJIF29OYk=";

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
