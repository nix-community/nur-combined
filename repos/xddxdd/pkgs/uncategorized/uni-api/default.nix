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
  version = "1.7.276-unstable-2026-12-14";
  src = fetchFromGitHub {
    owner = "yym68686";
    repo = "uni-api";
    rev = "426c9bcd9c55f1ba665bcdba21fa84b4af4b7335";
    hash = "sha256-Mw3nMfNjzZG+InF4qJFSAqCusVheeUiABNDC4m5dYMM=";
  };
  __structuredAttrs = true;
  strictDeps = true;
  cargoHash = "sha256-Cn/gtDYhG/OofJZ00966zhNwq0rETyI80Jtn/HHR8Qw=";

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
