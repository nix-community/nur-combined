{
  findutils,
  sops,
  yes,
  static-nix-shell,
}:
static-nix-shell.mkBash {
  pname = "sane-secrets-update-keys";
  srcRoot = ./.;
  packages = {
    inherit
      findutils
      sops
      yes
      ;
  };
}
