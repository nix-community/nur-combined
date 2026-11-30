{
  lib,
  pkgs,
  fetchFromGitHub,
  useVariableFont ? true,
  nix-update-script,
}:

let
  src = fetchFromGitHub {
    owner = "tonsky";
    repo = "FiraCode";
    rev = "83c648bb84de0bca8ae1b4b23c84a4d2df2aba5c";
    sha256 = "sha256-6Pq0HS25ORayBpFJZ3EVMiIrA+oLdHCLaXhOhj//p7U=";
  };

  updateScript = nix-update-script {
    extraArgs = [
      "--version"
      "branch"
      "--override-filename"
      "pkgs/fira-code/package.nix"
    ];
  };

  meta = {
    description = "Monospaced font with programming ligatures";
    homepage = "https://github.com/tonsky/FiraCode";
    license = lib.licenses.ofl;
  };

in
if useVariableFont then
  pkgs.callPackage ./vf.nix {
    inherit meta src updateScript;
    inherit (pkgs.python3Packages) fontmake gftools;
  }
else
  pkgs.callPackage ./ttf.nix {
    inherit meta src updateScript;
    inherit (pkgs.python3Packages) fontmake;
  }
