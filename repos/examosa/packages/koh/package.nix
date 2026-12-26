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
  version = "0.21.1";

  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "gold-silver-copper";
    repo = "koh";
    tag = "v${finalAttrs.version}";
    hash = "sha256-HPiUctFRh+0mzuHZVMNqGMJuLDIW0MngpToTjBm7RLM=";
  };

  cargoHash = "sha256-j6bOqt85HFAA00C4bHjvGKGcHU0mJ+xHVa0g/Os51bQ=";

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
