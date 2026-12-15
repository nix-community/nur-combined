{ pkgs }:
{
  animeko = pkgs.callPackage ./animeko { };
  botmux = pkgs.callPackage ./botmux { };
  breath-wallpapers = pkgs.callPackage ./breath-wallpapers { };
  cc-switch = pkgs.callPackage ./cc-switch { };
  claude-cage = pkgs.callPackage ./claude-cage { };
  crm = pkgs.callPackage ./crm { };
  docker-easyconnect = pkgs.callPackage ./docker-easyconnect { };
  endeavouros-community-wallpapers = pkgs.callPackage ./endeavouros-community-wallpapers { };
  endeavouros-wallpapers = pkgs.callPackage ./endeavouros-wallpapers { };
  grub-theme-dedsec = pkgs.callPackage ./grub-theme-dedsec { };
  hokit = pkgs.callPackage ./hokit { };
  qoder = pkgs.callPackage ./qoder { };
  qoder-cn = pkgs.callPackage ./qoder-cn { };
  tela-icon-theme = pkgs.callPackage ./tela-icon-theme { };
  token-monitor = pkgs.callPackage ./token-monitor { };
  trae-cn = pkgs.callPackage ./trae-cn { };
  typora = pkgs.callPackage ./typora { };
  whitesur-kde = pkgs.callPackage ./whitesur-kde { };
  xjtu-course-genius = pkgs.callPackage ./xjtu-course-genius { };
  xjtu-dzhz = pkgs.callPackage ./xjtu-dzhz { };
  xjtutoolbox = pkgs.callPackage ./xjtutoolbox { };
}
