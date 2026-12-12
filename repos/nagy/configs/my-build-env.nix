{
  pkgs,
  nur,
  dot,
  flakes,
}:

let
  self = import ../. { inherit pkgs nur; };
  hostSystem = pkgs.stdenv.hostPlatform.system;
in
{

  imports = [
    ../modules/alacritty.nix
    ../modules/desktop.nix
    ../modules/emacs.nix
    ../modules/firefox.nix
    ../modules/fonts.nix
    ../modules/fzf.nix
    ../modules/git.nix
    ../modules/go.nix
    ../modules/gtk.nix
    ../modules/hledger.nix
    ../modules/htop.nix
    ../modules/javascript.nix
    ../modules/keyboard_layout.nix
    ../modules/kubernetes.nix
    ../modules/ncdu.nix
    ../modules/neovim.nix
    ../modules/nix.nix
    ../modules/openstack.nix
    ../modules/opentofu.nix
    ../modules/ai.nix
    ../modules/python.nix
    ../modules/restic.nix
    ../modules/shortcommands_common.nix
    ../modules/shortcommands.nix
    ../modules/starship.nix
    ../modules/typst.nix
    ../modules/xcompose.nix
    ../modules/yggdrasil.nix
  ];

  environment.systemPackages = [
    pkgs.playerctl
    pkgs.imagemagickBig
    pkgs.ocrmypdf
    pkgs.curl
    pkgs.websocat
    self.ggufmeta
    flakes.jsonrpc-httpproxy.packages.${hostSystem}.jsonrpc-httpproxy
    self.pngattach
    pkgs.libjxl
    pkgs.disko
    (pkgs.callPackage dot { inherit nur; }).bin
    pkgs.xh
  ];

  services.xserver.enable = true;

  nagy.emacs.packageDirectories = [ (dot + "/emacs") ];

  boot.isContainer = true;
  system.stateVersion = "26.11";
  # nixpkgs.config.allowUnfree = true;

}
