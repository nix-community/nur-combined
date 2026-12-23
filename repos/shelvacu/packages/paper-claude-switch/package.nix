{
  lib,
  rustPlatform,
  fetchFromGitHub,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "paper-claude-switch";
  version = "0.7.5";

  src = fetchFromGitHub {
    owner = "Cazorlas";
    repo = "Paper.Claude-switcher";
    tag = "v${finalAttrs.version}";
    hash = "sha256-VmvBYH8vclW7MJTVmz2y6+UDiMbzHw2xkQY96WIsYpE=";
  };

  cargoHash = "sha256-n6hfCGjwWGtg/ctLK38oueUCu+ij0PMm2UElVdVidGE=";

  doCheck = false;

  meta = {
    description = "Multi-account switcher for Claude Code with automatic switching before the usage limit";
    homepage = "https://github.com/Cazorlas/Paper.Claude-switcher";
    license = lib.licenses.mit;
    mainProgram = "paper-claude-switch";
  };
})
