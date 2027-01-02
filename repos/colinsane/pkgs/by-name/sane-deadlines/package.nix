{
  date,
  gnused,
  static-nix-shell,
}:
static-nix-shell.mkYsh {
  pname = "sane-deadlines";
  srcRoot = ./.;
  packages = {
    inherit
      date
      gnused
      ;
  };
}
