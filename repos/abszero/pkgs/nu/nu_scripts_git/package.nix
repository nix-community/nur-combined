{ nu_scripts, fetchFromGitHub }:
nu_scripts.overrideAttrs (
  final: prev: {
    version = "0-unstable-2026-12-23";
    src = fetchFromGitHub {
      owner = "nushell";
      repo = "nu_scripts";
      rev = "d1b4bafa9e3157c760b7c2240865d8fba6746240";
      hash = "sha256-OBcOX0bLiGwy45VzYAidfyvB93xbQFxx8iVtxCWWfmc=";
    };
  }
)
