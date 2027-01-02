{
  common-updater-scripts,
  coreutils,
  curl,
  gnugrep,
  static-nix-shell,
}:
static-nix-shell.mkYsh {
  pname = "addon-version-lister";
  packages = {
    inherit
      common-updater-scripts
      coreutils
      curl
      gnugrep
      ;
  };
  srcRoot = ./.;
}
