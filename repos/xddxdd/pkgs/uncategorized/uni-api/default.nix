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
  version = "1.7.276-unstable-2026-12-30";
  src = fetchFromGitHub {
    owner = "yym68686";
    repo = "uni-api";
    rev = "7b751aa87becd2070af0d996ee8889566e4d606a";
    hash = "sha256-aZZb0jZfsrzQ8iwc1kklC4bVtTMEHLv4OYq1fiTdUWU=";
  };
  __structuredAttrs = true;
  strictDeps = true;
  cargoHash = "sha256-cuiyDB/jBLyDAVeixG8qD+eH6yQ86ZFHTRvOTXGqE5w=";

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
