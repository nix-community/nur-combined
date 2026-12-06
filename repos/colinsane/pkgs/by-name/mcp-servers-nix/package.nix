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
  version = "0-unstable-2026-12-05";
  src = fetchFromGitHub {
    owner = "natsukium";
    repo = "mcp-servers-nix";
    rev = "e3cf47b8dcf447ea695f637e575f231f310254d6";
    hash = "sha256-04RanyoM1b43wqOoWeXHVEoOFkBxe7NaDkCc99A1a5o=";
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
