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
  version = "1.7.276-unstable-2026-12-25";
  src = fetchFromGitHub {
    owner = "yym68686";
    repo = "uni-api";
    rev = "07f479ba9276f5d4a5f5b5afba2a9d4b07f001e3";
    hash = "sha256-dvNliqnVMXRtkxLOPK5OPly+qpRZuvytbCE1WvUP3IU=";
  };
  __structuredAttrs = true;
  strictDeps = true;
  cargoHash = "sha256-f7cizFpoYkZhPFtAP8WrL2vqoEQS/iA7UXYM+59ehzs=";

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
