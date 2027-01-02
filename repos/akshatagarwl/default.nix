# akshatagarwl's NUR packages. Takes pkgs; never imports <nixpkgs> itself.
{pkgs ? import <nixpkgs> {}}: let
  # Packages name their maintainer as lib.maintainers.akshatagarwl, as they
  # would in nixpkgs. Supply the entry until every nixpkgs NUR evaluates
  # against has it (NixOS/nixpkgs#602956 renames humancalico to it).
  lib = pkgs.lib.extend (_: prev: {
    maintainers =
      {
        akshatagarwl = {
          email = "hey@akshat.dev";
          github = "akshatagarwl";
          githubId = 51334444;
          name = "Akshat Agarwal";
        };
      }
      // prev.maintainers;
  });
  callPackage = path: pkgs.callPackage path {inherit lib;};
in {
  lib = import ./lib {inherit pkgs;};
  nixosModules = import ./nixos-modules;
  overlays = import ./overlays;

  agent-vault = callPackage ./pkgs/agent-vault;
  baros = callPackage ./pkgs/baros;
  ardia = callPackage ./pkgs/ardia;
  backplane = callPackage ./pkgs/backplane;
  benchstat = callPackage ./pkgs/benchstat;
  cargo-dylint = callPackage ./pkgs/cargo-dylint;
  cargo-hawk = callPackage ./pkgs/cargo-hawk;
  cargo-unused-allow = callPackage ./pkgs/cargo-unused-allow;
  cargo-workspace-unused-pub = callPackage ./pkgs/cargo-workspace-unused-pub;
  # Pi Roam's daemon for Linux SSH hosts, static so it runs on any distribution.
  # A Roam server on another system finds it through PI_ROAM_PI_ENV_DAEMONS.
  pi-env-daemon = (pkgs.pkgsStatic.callPackage ./pkgs/pi-roam {inherit lib;}).daemon.overrideAttrs {
    meta = {
      description = "Pi's remote execution daemon, which Pi Roam runs on SSH hosts";
      homepage = "https://pi.dev/roam";
      license = lib.licenses.mit;
      maintainers = [lib.maintainers.akshatagarwl];
      mainProgram = "pi-env";
      platforms = ["aarch64-linux" "x86_64-linux"];
    };
  };
  casita = callPackage ./pkgs/casita;
  cua-driver = callPackage ./pkgs/cua-driver;
  ekacache = callPackage ./pkgs/ekacache;
  pmat = callPackage ./pkgs/pmat;
  pi-roam = callPackage ./pkgs/pi-roam;
  pi-roam-tailnet = callPackage ./pkgs/pi-roam-tailnet;
  pi-session-sync = callPackage ./pkgs/pi-session-sync;
  rexboard = callPackage ./pkgs/rexboard;
  snaptune = callPackage ./pkgs/snaptune;
  telemetrygen = callPackage ./pkgs/telemetrygen;
  warnalyzer = callPackage ./pkgs/warnalyzer;
  workerd = callPackage ./pkgs/workerd;
}
