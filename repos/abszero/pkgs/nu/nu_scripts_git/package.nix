{ nu_scripts, fetchFromGitHub }:
nu_scripts.overrideAttrs (
  final: prev: {
    version = "0-unstable-2026-12-28";
    src = fetchFromGitHub {
      owner = "nushell";
      repo = "nu_scripts";
      rev = "0ec88f1d74da130ea3595a204798545c54342a50";
      hash = "sha256-M/GSyqn5+envKCro+1qdnXsjgyjPJoDDKNI8uheRxKg=";
    };
  }
)
