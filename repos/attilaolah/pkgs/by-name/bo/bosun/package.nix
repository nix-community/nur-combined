{
  lib,
  rustPlatform,
  source,
  sqlite,
  zstd,
  pkg-config,
  git,
}:
rustPlatform.buildRustPackage {
  pname = "bosun";
  version = lib.removePrefix "v" source.version;
  inherit (source) src;

  cargoHash = "sha256-sy9kzcv7SqJmL7eFZzgMSRIFOAS4br4gt6HJCHX7JAo=";
  buildInputs = [sqlite zstd];
  nativeBuildInputs = [pkg-config];
  nativeCheckInputs = [git];

  meta = {
    description = "Tmux-native orchestrator for AI agent sessions";
    homepage = "https://github.com/yetidevworks/bosun";
    license = lib.licenses.mit;
    mainProgram = "bosun";
    maintainers = with lib.maintainers; [attila];
    sourceProvenance = [lib.sourceTypes.fromSource];
  };
}
