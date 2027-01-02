{
  lib,
  haskell,
  haskellPackages,
  fetchFromGitHub,
}:
let
  oriel = haskellPackages.callPackage (
    {
      mkDerivation,
      aeson,
      base,
      base16-bytestring,
      bytestring,
      containers,
      cryptohash-sha256,
      directory,
      file-embed,
      filepath,
      http-types,
      QuickCheck,
      stm,
      text,
      time,
      transformers,
      vector,
      wai,
      warp,
    }:
    mkDerivation {
      pname = "oriel";
      version = "0.1.0.0-unstable-2026-12-24";
      src = fetchFromGitHub {
        owner = "lillycham";
        repo = "oriel";
        rev = "f46a9a8c61133180f7ed676ddb370692639c33b1";
        hash = "sha256-H14Rddba71BLg7hdoTK/DHEkrUXAoO8y2+HpxN79ifs=";
      };
      isLibrary = true;
      isExecutable = true;
      libraryHaskellDepends = [
        aeson
        base
        base16-bytestring
        bytestring
        containers
        cryptohash-sha256
        directory
        file-embed
        filepath
        http-types
        stm
        text
        time
        transformers
        vector
        wai
        warp
      ];
      executableHaskellDepends = [
        aeson
        base
        bytestring
        containers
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
        QuickCheck
        text
      ];
      description = "A purely functional, content-addressed, live-inspectable computing environment";
      homepage = "https://github.com/lillycham/oriel";
      license = lib.licenses.mit;
      mainProgram = "oriel";
    }
  ) { };
in
haskell.lib.justStaticExecutables (haskell.lib.dontHaddock oriel)
