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
  version = "1.7.276-unstable-2026-12-18";
  src = fetchFromGitHub {
    owner = "yym68686";
    repo = "uni-api";
    rev = "3286c4534a394f99545a9c9613d3928e3773d11c";
    hash = "sha256-Mx6RiLdvw3PiMMliI0/WJQAmYIMQrdQ+NnXSnE8CMpU=";
  };
  __structuredAttrs = true;
  strictDeps = true;
  cargoHash = "sha256-y2pckN/Copi8pwQuGWHgDUOdl8WxTb/+mqtr6koe/zo=";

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
