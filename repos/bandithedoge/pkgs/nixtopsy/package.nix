{
  clangStdenv,
  fetchFromGitHub,
  lib,
  nix-update-script,
  rustPlatform,
}:
rustPlatform.buildRustPackage.override { stdenv = clangStdenv; } (finalAttrs: {
  pname = "nixtopsy";
  version = "0.2.0";
  src = fetchFromGitHub {
    owner = "manic-systems";
    repo = "nixtopsy";
    rev = "v${finalAttrs.version}";
    hash = "sha256-zwe/5C0WkPVClAliR+HmKQOLiNAkjjEB/Cfr4fJORsw=";
  };
  cargoHash = "sha256-0r6KVGnFUvqdqp/wh3OcuSw1mRhheqXSTSXGGFF3hF4=";

  env.RUSTFLAGS = "-Clinker=clang";

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Interactively dissect your Nix closures";
    homepage = "https://github.com/manic-systems/nixtopsy";
    license = lib.licenses.mit;
    platforms = lib.platforms.unix;
    mainProgram = "nixtopsy";
    maintainers = [ lib.maintainers.bandithedoge ];
  };
})
