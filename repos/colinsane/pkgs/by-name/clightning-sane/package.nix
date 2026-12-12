{
  python3,
  static-nix-shell,
}:
static-nix-shell.mkPython3 {
  pname = "clightning-sane";
  srcRoot = ./.;
  packages = {
    "python3.pkgs.pyln-client" = python3.pkgs.pyln-client;
  };
}
