{
  dconf,
  libsecret,
  pkill,
  rm,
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
      rm
      systemctl
      ;
  };
}
