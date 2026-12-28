{
  curl,
  gnused,
  jq,
  lib,
  nix-prefetch-github,
  static-nix-shell,
}:
let
  self = static-nix-shell.mkBash {
    pname = "nixpkgs-bootstrap-updater";
    srcRoot = ./.;
    packages = {
      inherit
        curl
        gnused
        jq
        nix-prefetch-github
        ;
    };
    passthru.makeUpdateScript = { branch }: [
      (lib.getExe self)
      branch
    ];
  };
in
self
