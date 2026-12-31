{ nu_scripts, fetchFromGitHub }:
nu_scripts.overrideAttrs (
  final: prev: {
    version = "0-unstable-2026-12-31";
    src = fetchFromGitHub {
      owner = "nushell";
      repo = "nu_scripts";
      rev = "67d73381b1401f7f44ee6c78b2e4e2a04fc84de9";
      hash = "sha256-MQjxxzQawOUQrrOj15dt+uwBoDfy2qUbO6Z69mB7j7g=";
    };
  }
)
