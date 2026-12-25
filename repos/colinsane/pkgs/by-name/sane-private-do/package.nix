{
  mount,
  static-nix-shell,
  umount,
}:
static-nix-shell.mkBash {
  pname = "sane-private-do";
  srcRoot = ./.;
  packages = {
    inherit mount umount;
  };
}
