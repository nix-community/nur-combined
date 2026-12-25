{
  static-nix-shell,
  systemctl,
}:
static-nix-shell.mkYsh {
  pname = "sane-stop-all-servo";
  srcRoot = ./.;
  packages = {
    inherit systemctl;
  };
}
