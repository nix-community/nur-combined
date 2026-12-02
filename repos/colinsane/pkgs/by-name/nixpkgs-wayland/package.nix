{
  fetchFromGitHub,
  nix-update-script,
  pkgs,
}:
let
  version = "0-unstable-2026-11-30";
  src = fetchFromGitHub {
    owner = "nix-community";
    repo = "nixpkgs-wayland";
    rev = "08de5c451a50831072645333f4d037c8919d5d4a";
    hash = "sha256-6EKz8LPnVVAdqEKPz+dWRaHwXYTibVDElO20GPSeQHQ=";
  };
  overlay = import "${src}/overlay.nix";

  final = pkgs.extend overlay;
in
src.overrideAttrs (base: {
  # attributes required by update scripts
  inherit src version;
  pname = "nixpkgs-wayland";

  # passthru only nixpkgs-wayland's own packages -- not the whole nixpkgs-with-nixpkgs-wayland-as-overlay:
  passthru = base.passthru // {
    inherit overlay;
    pkgs = overlay final pkgs;
    updateScript = nix-update-script {
      extraArgs = [
        "--version"
        "branch"
      ];
    };
  };
})
