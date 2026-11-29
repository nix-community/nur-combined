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
  version = "0-unstable-2026-11-29";

  src = fetchFromGitHub {
    owner = "nix-community";
    repo = "NUR";
    rev = "c1abbfab1f0f6012d16789ed82870c6484307569";
    hash = "sha256-Nh8TEU5W6sdjMaZdlXq2cfexBbLW457yQNKkWeOme0A=";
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
