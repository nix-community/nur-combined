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
    rev = "4c5c70d1c016fdac62029810735f3105988f90c8";
    hash = "sha256-DF7VY/31YGyVlNVAEf9X7PqAy2TrF/O61MulMOpMI48=";
  };
  __structuredAttrs = true;
  strictDeps = true;
  cargoHash = "sha256-n+aO0ccjhKBZeYuf6UzJ5Pj0FMCL+6G56PXxHWhOabI=";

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
