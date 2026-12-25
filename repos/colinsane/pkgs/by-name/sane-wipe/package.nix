{
  dconf,
  libsecret,
  pkill,
  static-nix-shell,
  systemctl,
}:
static-nix-shell.mkBash {
  pname = "sane-wipe";
  srcRoot = ./.;
  packages = {
    inherit
      dconf
      libsecret
      pkill
      systemctl
      ;
  };
}
