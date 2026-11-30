{
  fetchFromGitHub,
  lib,
  nix-update-script,
  ps,
  rustPlatform,
  writableTmpDirAsHomeHook,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "koh";
  version = "0.20.0";

  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "gold-silver-copper";
    repo = "koh";
    tag = "v${finalAttrs.version}";
    hash = "sha256-VIh7FnMw5tr0Qf2x+PAwz80iS0kL6Hbuj4EiD+sFf7s=";
  };

  cargoHash = "sha256-PXhX8myNb9pVnUhU0AAtCOhtiMbEPaHUk+aOvbumkXg=";

  postPatch = ''
    substituteInPlace tests/e2e.rs \
      --replace-fail '"ps"' '"${lib.getExe ps}"'
  '';

  nativeCheckInputs = [writableTmpDirAsHomeHook];

  passthru.updateScript = nix-update-script {};

  meta = {
    description = "Peer-to-peer remote shell, inspired by mosh";
    homepage = "https://github.com/gold-silver-copper/koh";
    changelog = "https://github.com/gold-silver-copper/koh/blob/refs/tags/${finalAttrs.src.tag}/CHANGELOG.md";
    license = lib.licenses.mit;
    maintainers = [lib.maintainers.examosa];
    mainProgram = "koh";
  };
})
