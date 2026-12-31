{
  lib,
  rustPlatform,
  fetchFromGitHub,
  nix-update-script,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "epubveri";
  version = "0.63.0";
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "veripublica";
    repo = "epubveri";
    tag = "v${finalAttrs.version}";
    hash = "sha256-XX53WZQ9e+3R9WBiaZfEWA8SbWDZ4p1JbT1lrpyasRc=";
  };

  cargoHash = "sha256-1JWsp7a1ust03pUF6OC6mscxdkTsoR4KhWEzDVu3sxw=";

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
