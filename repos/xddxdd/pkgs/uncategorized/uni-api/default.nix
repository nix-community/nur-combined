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
  version = "1.7.276-unstable-2026-12-09";
  src = fetchFromGitHub {
    owner = "yym68686";
    repo = "uni-api";
    rev = "7bd8ebb005d0b1f3fc58581c21a62b68bccfddbb";
    hash = "sha256-ZzB40KzwtEhqjSQ/jKcsabI+UFzzikrcG8pEIuhfCvw=";
  };
  __structuredAttrs = true;
  strictDeps = true;
  cargoHash = "sha256-+91cDb0vEWbxG10PYGIcsYaWTaUNxjaIy3xfmNJKQ0A=";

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
