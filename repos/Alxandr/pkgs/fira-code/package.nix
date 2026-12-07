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
    rev = "5374c782344b36eaf1dda39247f9140bc653aa98";
    sha256 = "sha256-woHpbcWGoaHyAZmAefwt6xTe337lBIDMO4PfQQfh+yA=";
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
