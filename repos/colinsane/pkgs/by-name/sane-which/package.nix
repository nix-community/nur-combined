{
  file,
  gnugrep,
  readlink,
  static-nix-shell,
}:
static-nix-shell.mkBash {
  pname = "sane-which";
  srcRoot = ./.;
  packages = {
    inherit
      file
      gnugrep
      readlink
      ;
  };
}
