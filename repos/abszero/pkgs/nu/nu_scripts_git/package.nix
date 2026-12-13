{ nu_scripts, fetchFromGitHub }:
nu_scripts.overrideAttrs (
  final: prev: {
    version = "0-unstable-2026-12-12";
    src = fetchFromGitHub {
      owner = "nushell";
      repo = "nu_scripts";
      rev = "29819773d7699f38e8bd124d90947f2502d85729";
      hash = "sha256-HraFGI7CCr/qISWtp1Qd488scD5vQ33s6arB40nIMhg=";
    };
  }
)
