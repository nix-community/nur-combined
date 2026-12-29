{ nu_scripts, fetchFromGitHub }:
nu_scripts.overrideAttrs (
  final: prev: {
    version = "0-unstable-2026-12-29";
    src = fetchFromGitHub {
      owner = "nushell";
      repo = "nu_scripts";
      rev = "81ce303c546dd28ab8850bae12ddcd3d31a19d73";
      hash = "sha256-gp6qBSgWrT0WaPOT1/g3ILhlBp3+aR2Q38p6z7T8Hws=";
    };
  }
)
