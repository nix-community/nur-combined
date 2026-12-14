{ nu_scripts, fetchFromGitHub }:
nu_scripts.overrideAttrs (
  final: prev: {
    version = "0-unstable-2026-12-14";
    src = fetchFromGitHub {
      owner = "nushell";
      repo = "nu_scripts";
      rev = "f5bbbf833ec57ad6c2fe94a938ab408d10484b25";
      hash = "sha256-wgUa3VYo76LeR3q/tgcSWwxQPYIacmyS4X55QoXndtE=";
    };
  }
)
