{
  lib,
  haskell,
  haskellPackages,
  fetchFromGitHub,
}:
let
  # Keep these dependencies in sync with the upstream skillx.nix (cabal2nix output).
  skillx = haskellPackages.callPackage (
    {
      mkDerivation,
      aeson,
      base,
      bytestring,
      containers,
      directory,
      filepath,
      optparse-applicative,
      tasty,
      tasty-hunit,
      tasty-quickcheck,
      temporary,
      text,
      toml-parser,
    }:
    mkDerivation {
      pname = "skillx";
      version = "0.1.0.0-unstable-2026-11-13";
      src = fetchFromGitHub (import ./source.nix);
      isLibrary = true;
      isExecutable = true;
      libraryHaskellDepends = [
        aeson
        base
        bytestring
        containers
        directory
        filepath
        optparse-applicative
        text
        toml-parser
      ];
      executableHaskellDepends = [ base ];
      testHaskellDepends = [
        aeson
        base
        bytestring
        containers
        directory
        filepath
        tasty
        tasty-hunit
        tasty-quickcheck
        temporary
        text
      ];
      description = "A declarative multi-harness skill graph compiler and manager";
      homepage = "https://github.com/lillycham/skillx";
      license = lib.licenses.mit;
      mainProgram = "skillx";
    }
  ) { };
in
haskell.lib.justStaticExecutables (haskell.lib.dontHaddock skillx)
