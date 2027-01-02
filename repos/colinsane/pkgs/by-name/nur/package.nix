{
  callPackage,
  fetchFromGitHub,
  nix-update-script,
  nixpkgs-bootstrap,
  stdenv,
  update-guard,
  updater-tools,
}:
let
  # TODO: this should actually just be nur's `nixpkgs` flake lock.
  # i want to match it as closely as possible, so i can stop dealing with broken updates.
  pkgs = nixpkgs-bootstrap.master.unpatchedNixpkgs;
in
stdenv.mkDerivation (finalAttrs: {
  pname = "nur";
  version = "0-unstable-2027-01-01";

  src = fetchFromGitHub {
    owner = "nix-community";
    repo = "NUR";
    rev = "a11ad465594ae5a264b39e6503acdb2d9959ae4b";
    hash = "sha256-pztnICH9aU97dujnCTl6f4t4kwB5D67pOrFTAha8Y00=";
  };

  passthru =
    let
      nurOutputs = import finalAttrs.src {
        inherit pkgs;
        nurpkgs = pkgs;
      };
    in
    nurOutputs
    // {
      unlocked = callPackage ./unlocked.nix {
        nur = finalAttrs.finalPackage;
      };
      updateScript = updater-tools.requireAll [
        update-guard.weekly
        (nix-update-script {
          extraArgs = [
            "--version"
            "branch"
          ];
        })
      ];
    };

  meta = {
    documentation = "https://nur.nix-community.org/documentation";
    homepage = "https://github.com/nix-community/NUR";
  };
})
