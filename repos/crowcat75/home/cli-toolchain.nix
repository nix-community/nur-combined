{ pkgs, lib, ... }:
{
  home.packages = [
    pkgs.angle-grinder
    pkgs.jc
  ];

  programs.navi = {
    enable = lib.mkDefault true;
    enableBashIntegration = lib.mkDefault false;
    enableZshIntegration = lib.mkDefault false;
    settings.style = {
      tag.color = lib.mkDefault "white";
      comment = {
        color = lib.mkDefault "red";
        width_percentage = lib.mkDefault 42;
        min_width = lib.mkDefault 45;
      };
      snippet.color = lib.mkDefault "white";
    };
  };
}
