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
  version = "1.7.276-unstable-2026-12-26";
  src = fetchFromGitHub {
    owner = "yym68686";
    repo = "uni-api";
    rev = "c8462405e1c2f2be329e3324898076785ec1a3b4";
    hash = "sha256-LGblRNxEw0dfyBNrwhhU4ESk4ZACqBjAXmGyBH+DZkk=";
  };
  __structuredAttrs = true;
  strictDeps = true;
  cargoHash = "sha256-aZ0uFxjDB2aMDCoSlHSPPlkA1dSPSJwkWWKw9MS3mwM=";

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
