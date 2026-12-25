{ nu_scripts, fetchFromGitHub }:
nu_scripts.overrideAttrs (
  final: prev: {
    version = "0-unstable-2026-12-25";
    src = fetchFromGitHub {
      owner = "nushell";
      repo = "nu_scripts";
      rev = "4e8607a384f7bfebb1a9555a786308e704649057";
      hash = "sha256-xy+/o0ow4om2FonvXEUakcWZ99G2ZvuwSxohU1A0nl8=";
    };
  }
)
