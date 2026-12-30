{
  lib,
  nix-update-script,
  rustPlatform,
  fetchFromGitHub,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "valafmt";
  version = "0-unstable-2026-12-29";
  src = fetchFromGitHub {
    owner = "Aylur";
    repo = "valafmt";
    rev = "a5c0bb5829bb69172f5a91904c7229836805eb23";
    hash = "sha256-/crU0WLJ4VFdLaJOEnjTkz9SQf8Ol316sBCtnjkI0uY=";
  };

  cargoHash = "sha256-ykBT4YOqSPtZKUnhjv4hlxQJIwe91FVECfHbOZrBk4I=";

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
