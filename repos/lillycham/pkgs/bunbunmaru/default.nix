{
  lib,
  haskell,
  haskellPackages,
  fetchFromGitHub,
}:
let
  # Keep these dependencies in sync with the upstream bunbunmaru.nix (cabal2nix output).
  bunbunmaru = haskellPackages.callPackage (
    {
      mkDerivation,
      aeson,
      array,
      async,
      base,
      base64-bytestring,
      bytestring,
      containers,
      direct-sqlite,
      directory,
      file-embed,
      filepath,
      optparse-applicative,
      tasty,
      tasty-hunit,
      tasty-quickcheck,
      temporary,
      text,
      time,
      unordered-containers,
      vty,
      vty-unix,
      zstd,
    }:
    mkDerivation {
      pname = "bunbunmaru";
      version = "0.1.0.0-unstable-2027-01-02";
      src = fetchFromGitHub {
        owner = "lillycham";
        repo = "bunbunmaru";
        rev = "5aa3a5192c99088d2bb2ea0a8e50c093f8aaea1c";
        hash = "sha256-EMmBHuXLP38ccy/q9Kvz67xA1ohgtpZ1sqjnMhkeMvM=";
      };
      isLibrary = true;
      isExecutable = true;
      libraryHaskellDepends = [
        aeson
        array
        async
        base
        base64-bytestring
        bytestring
        containers
        direct-sqlite
        directory
        file-embed
        filepath
        text
        time
        unordered-containers
        vty
        vty-unix
        zstd
      ];
      executableHaskellDepends = [
        base
        containers
        directory
        optparse-applicative
        text
        time
      ];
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
        time
      ];
      description = "A gossip newspaper about your year with language models";
      homepage = "https://github.com/lillycham/bunbunmaru";
      license = lib.licenses.mit;
      mainProgram = "bunbunmaru";
    }
  ) { };
in
haskell.lib.justStaticExecutables (haskell.lib.dontHaddock bunbunmaru)
