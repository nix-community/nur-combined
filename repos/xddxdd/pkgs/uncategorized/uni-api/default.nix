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
  version = "1.7.276-unstable-2026-12-08";
  src = fetchFromGitHub {
    owner = "yym68686";
    repo = "uni-api";
    rev = "dd94c981a07adfe4a73f50026b2fe73f62dc6b34";
    hash = "sha256-fzqR0nkc8QPluTKbiYPCxXtK2eBmC+fgnN4IDTTBw8I=";
  };
  __structuredAttrs = true;
  strictDeps = true;
  cargoHash = "sha256-NUdr3Ld1M7t+tEaBFn11uPfKxlJsEzVNpiWTDtoZ+9g=";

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
