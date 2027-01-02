{
  kill,
  static-nix-shell,
  systemctl,
}:
static-nix-shell.mkBash {
  pname = "sane-private-unlock";
  srcRoot = ./.;
  packages = {
    inherit
      kill
      systemctl
      ;
  };
}
