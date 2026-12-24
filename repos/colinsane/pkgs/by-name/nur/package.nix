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
  version = "0-unstable-2026-12-24";

  src = fetchFromGitHub {
    owner = "nix-community";
    repo = "NUR";
    rev = "ddbade0aee849b4d6b3f942fc28e8ccd9c78d3d6";
    hash = "sha256-c4Upv5jR25+w2elfV04wVK5IKlLFU0X08mvkaJJcHEQ=";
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
