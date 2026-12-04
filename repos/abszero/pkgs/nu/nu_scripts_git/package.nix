{ nu_scripts, fetchFromGitHub }:
nu_scripts.overrideAttrs (
  final: prev: {
    version = "0-unstable-2026-12-04";
    src = fetchFromGitHub {
      owner = "nushell";
      repo = "nu_scripts";
      rev = "2a068d1e16640b2ff616192e969f0908861537e6";
      hash = "sha256-+WTK2lOZndZEajlmGx39Z2Dflbvt3ogVpKEuDSDNP34=";
    };
  }
)
