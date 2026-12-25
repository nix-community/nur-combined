{
  miniupnpc,
  sane-ssdp,
  static-nix-shell,
}:
static-nix-shell.mkPython3 {
  pname = "sane-ip-port-forward";
  srcRoot = ./.;
  packages = {
    inherit
      miniupnpc
      sane-ssdp
      ;
  };
}
