{ nu_scripts, fetchFromGitHub }:
nu_scripts.overrideAttrs (
  final: prev: {
    version = "0-unstable-2026-11-30";
    src = fetchFromGitHub {
      owner = "nushell";
      repo = "nu_scripts";
      rev = "0ddf379ce73842c59a1cea27c288da6025295849";
      hash = "sha256-AO5t354GM3VQGaZxGwOURcUBIbKCpgoGvVfotMo5MoA=";
    };
  }
)
