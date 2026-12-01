{ lib
, stdenv
, python3
, fetchFromGitHub
, git
}:

{
  shake-tune = import ./shake-tune.nix {
    inherit lib stdenv python3 fetchFromGitHub git;
  };

  cartographer = import ./cartographer.nix {
    inherit lib stdenv python3 fetchFromGitHub git;
  };

  tmc_autotune = import ./tmc_autotune.nix {
    inherit lib stdenv python3 fetchFromGitHub git;
  };

  led_effect = import ./led_effect.nix {
    inherit lib stdenv python3 fetchFromGitHub git;
  };

  # Future plugins can be added here.
}
