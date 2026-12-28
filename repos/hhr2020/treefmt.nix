{
  projectRootFile = "treefmt.nix";
  settings.global.excludes = [
    "LICENSE"
    "*.toml"
  ];

  programs.deadnix.enable = true;
  programs.nixfmt.enable = true;
  programs.yamlfmt.enable = true;
}
