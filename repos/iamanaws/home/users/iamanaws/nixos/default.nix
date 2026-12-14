{
  pkgs,
  ...
}:

{
  imports = [
    ../.
    ./graphical.nix
    ../config/shell/bash.nix
  ];

  home.packages = with pkgs; [ ];
}
