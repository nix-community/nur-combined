{
  fetchFromGitHub,
  nix-update-script,
  pkgs,
}:
let
  version = "0-unstable-2026-12-05";
  src = fetchFromGitHub {
    owner = "nix-community";
    repo = "nixpkgs-wayland";
    rev = "b4d4b9deb8ec53aed4656235b85b6a1e011c3156";
    hash = "sha256-z7uvpc0noj9ZvVHZX0QtMgKmm2v17HHWy3dMpiG60Lg=";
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
