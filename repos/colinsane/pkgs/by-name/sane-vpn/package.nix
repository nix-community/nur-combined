{
  bunpen,
  iproute2,
  networkmanager-split,
  sane-ip-check,
  static-nix-shell,
  systemctl,
}:
static-nix-shell.mkPython3 {
  pname = "sane-vpn";
  srcRoot = ./.;
  packages = {
    inherit
      bunpen
      iproute2
      sane-ip-check
      systemctl
      ;
    "networkmanager-split.nmcli" = networkmanager-split.nmcli;
  };
}
