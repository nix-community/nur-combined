{ nu_scripts, fetchFromGitHub }:
nu_scripts.overrideAttrs (
  final: prev: {
    version = "0-unstable-2027-01-01";
    src = fetchFromGitHub {
      owner = "nushell";
      repo = "nu_scripts";
      rev = "e434f6db20bcd57b68045318e14b28de47d876a7";
      hash = "sha256-+OpDnAQlk0iIJm74lKVqKqlkeHT2+m3MV9s/6lsPwJ8=";
    };
  }
)
