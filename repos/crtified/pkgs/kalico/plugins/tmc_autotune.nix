{ lib
, stdenv
, python3
, fetchFromGitHub
, git
}:

let
  inherit (import ./builders.nix { inherit lib stdenv python3 git; }) mkPlugin;

  # Upstream does not tag releases regularly (the newest tag, v0.2.0, is from
  # 2023 while the branch is hundreds of commits ahead), so this tracks the tip
  # of `main`. Update with:
  #   nix-update --flake --version branch=main kalico-plugins.tmc_autotune
  version = "0.2.0-unstable-2026-12-09";
in
mkPlugin {
  pname = "kalico-plugin-tmc_autotune";
  inherit version;

  src = fetchFromGitHub {
    owner = "andrewmcgr";
    repo = "klipper_tmc_autotune";
    rev = "9dfa141dc2e783760d0bcdf803bb3b09701ab063";
    hash = "sha256-kNdqFMkubc+O5Md4kimvA5iicdzUixid8EjZ70RpGos=";
  };

  # autotune_tmc.py loads this database relative to its own location.
  extraFiles = [ "motor_database.cfg" ];

  description = "Automatic TMC driver configuration and tuning for Klipper and Kalico";

  longDescription = ''
    Klipper TMC Autotune calculates good values for most registers of TMC
    stepper motor drivers from the motor's datasheet information and a
    selected tuning goal. It enables StealthChop by default on Z motors and
    extruders, uses CoolStep where possible, and switches to full-step
    operation at high speeds.

    Configure one section per stepper, referencing a motor from the bundled
    database:

      [autotune_tmc stepper_x]
      motor: ldo-42sth48-2004mah

    Values can be adjusted at runtime with the AUTOTUNE_TMC G-code command.
  '';

  license = lib.licenses.gpl3Only;
}
