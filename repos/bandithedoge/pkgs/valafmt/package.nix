{
  lib,
  nix-update-script,
  rustPlatform,
  fetchFromGitHub,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "valafmt";
  version = "0-unstable-2026-12-28";
  src = fetchFromGitHub {
    owner = "Aylur";
    repo = "valafmt";
    rev = "c090d52495f7785f8442bdd6d25a28a46e09fc10";
    hash = "sha256-X+mPfDN3DdqP51mIwxg7rlXAkm5dWrvTAVV9opZrPo0=";
  };

  cargoHash = "sha256-55Q5HUjktaVyw3ldeI1YgFi63xAsIZE4Z/Rj4+hwEdQ=";

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--version"
      "branch"
    ];
  };

  meta = {
    description = "Opinionated code formatter for Vala";
    homepage = "https://github.com/Aylur/valafmt";
    license = lib.licenses.mit;
    platforms = lib.platforms.unix;
    mainProgram = "valafmt";
    maintainers = [ lib.maintainers.bandithedoge ];
  };
})
