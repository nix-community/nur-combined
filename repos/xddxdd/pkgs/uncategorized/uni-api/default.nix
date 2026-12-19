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
  version = "1.7.276-unstable-2026-12-19";
  src = fetchFromGitHub {
    owner = "yym68686";
    repo = "uni-api";
    rev = "b3cb5867759201192cf7320fd60caa8124ec3d21";
    hash = "sha256-PanLXFanLDAqAQEwMx0YXe59AiZQHYvcsYRe3xeC120=";
  };
  __structuredAttrs = true;
  strictDeps = true;
  cargoHash = "sha256-G0QLtbZ1X6/Nw4yaKpvucr3fsdW7qTKK7US18Z9vCzM=";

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
