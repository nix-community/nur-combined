{
  lib,
  haskell,
  haskellPackages,
  fetchFromGitHub,
}:
let
  # Keep these dependencies in sync with the upstream thrash.nix (cabal2nix output).
  thrash = haskellPackages.callPackage (
    {
      mkDerivation,
      base,
      bytestring,
      containers,
      optparse-applicative,
      tasty,
      tasty-hunit,
      tasty-quickcheck,
    }:
    mkDerivation {
      pname = "thrash";
      version = "0.1.0.0-unstable-2026-12-26";
      src = fetchFromGitHub {
        owner = "lillycham";
        repo = "thrash";
        rev = "99865848b82b52bbe0818a0bc35f5e350a2b3bd7";
        hash = "sha256-cRUDb99l0Hij5UtDD4SC5fhlEMs3oNlTa+yOHiwtUdw=";
      };
      isLibrary = true;
      isExecutable = true;
      libraryHaskellDepends = [
        base
        bytestring
        containers
      ];
      executableHaskellDepends = [
        base
        containers
        optparse-applicative
      ];
      testHaskellDepends = [
        base
        tasty
        tasty-hunit
        tasty-quickcheck
      ];
      description = "Hard drive noises for computers without a hard drive";
      homepage = "https://github.com/lillycham/thrash";
      license = lib.licenses.mit;
      mainProgram = "thrash";
      # The drive model and synth are portable, but the disk monitor and audio output (cbits/mac.m) are macOS-only.
      platforms = lib.platforms.darwin;
    }
  ) { };
in
haskell.lib.justStaticExecutables (haskell.lib.dontHaddock thrash)
