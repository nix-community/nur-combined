# TODO: serena: disable remote news fetch on launch (serena.dashboard:_fetch_news)
{
  fetchFromGitHub,
  flake-inputs,
  nix-update-script,
  pkgs,
  update-guard,
  updater-tools,
}:
let
  version = "0-unstable-2026-11-29";
  src = fetchFromGitHub {
    owner = "natsukium";
    repo = "mcp-servers-nix";
    rev = "1e66869d83cb811d2ec801caf99bb2c8f48df7e3";
    hash = "sha256-oguzlcTvgATPZIRJtHQZy4bL/gr8Fe8etq8fE3zsfhs=";
  };
  flake = flake-inputs.import-flake {
    inherit src;
  };
  overlay = flake.overlays.default;
  packages =
    let
      self = pkgs.extend overlay;
    in
    overlay self pkgs;
in
src.overrideAttrs (base: {
  # attributes required by update scripts.
  # the main output of this derivation is `pkgs.mcp-servers-nix.flake.outputs`.
  inherit src version;
  pname = "mcp-servers-nix";

  passthru = base.passthru // {
    inherit flake overlay packages;
    updateScript = updater-tools.requireAll [
      (update-guard.days 2)
      (nix-update-script {
        extraArgs = [
          "--version"
          "branch"
        ];
      })
    ];
  };
})
