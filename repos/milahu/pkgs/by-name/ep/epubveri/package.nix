{
  lib,
  rustPlatform,
  fetchFromGitHub,
  nix-update-script,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "epubveri";
  version = "0.61.0";
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "veripublica";
    repo = "epubveri";
    tag = "v${finalAttrs.version}";
    hash = "sha256-CzpKLyXoYZXLnSHWNwY+PgsguZiWhD77fkYDp+CX6Wk=";
  };

  cargoHash = "sha256-4XxdDLvzJLDQ41xzTD8WHV1xq7GCZneWbOFlhvuZeMw=";

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Pure-Rust EPUB validator — a fast, JVM-free, embeddable alternative to epubcheck";
    homepage = "https://github.com/veripublica/epubveri";
    changelog = "https://github.com/veripublica/epubveri/blob/${finalAttrs.src.rev}/CHANGELOG.md";
    license = lib.licenses.agpl3Only;
    maintainers = with lib.maintainers; [ ];
    mainProgram = "epubveri";
  };
})
