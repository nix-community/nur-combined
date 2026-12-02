{ nu_scripts, fetchFromGitHub }:
nu_scripts.overrideAttrs (
  final: prev: {
    version = "0-unstable-2026-12-02";
    src = fetchFromGitHub {
      owner = "nushell";
      repo = "nu_scripts";
      rev = "02ad75c09dc62b27b0f5452ddd57bfd9c977d3bb";
      hash = "sha256-bptlMT63u/9ebKnTYNfeEPE0IE5dEfHH5RslvKtfnkA=";
    };
  }
)
