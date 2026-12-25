{
  kill,
  killall,
  pidof,
  playerctl,
  sane-open,
  static-nix-shell,
  sway,
  systemctl,
  wireplumber,
}:
static-nix-shell.mkYsh {
  pname = "sane-input-handler";
  srcRoot = ./.;
  packages = {
    inherit
      kill
      killall
      pidof
      playerctl
      sane-open
      sway
      systemctl
      wireplumber
      ;
  };
}
