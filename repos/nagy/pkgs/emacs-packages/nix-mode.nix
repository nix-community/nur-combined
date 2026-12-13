{
  super,
  pkgs,
  ...
}:
super.nix-mode.overrideAttrs {
  src = pkgs.fetchFromGitHub {
    owner = "nagy";
    repo = "nix-mode";
    rev = "7e378d2b321e6903fa1a5346f66ff9264e2aa4dc";
    hash = "sha256-OkrsKk0mqbWfWXnFqUwheIoib8QwCP6EWvnn2wQ8A3A=";
  };
  preferLocalBuild = true;
  allowSubstitutes = false;
}
