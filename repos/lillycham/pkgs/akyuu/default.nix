{
  lib,
  haskell,
  haskellPackages,
  fetchFromGitHub,
  installShellFiles,
  makeWrapper,
  scdoc,
  bash,
  coreutils,
  git,
  openssh,
  zstd,
}:
let
  # The dependencies come from akyuu.nix of the project (cabal2nix output).
  # Update them from that file when the project changes them.
  akyuu = haskellPackages.callPackage (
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
      filelock,
      filepath,
      http-types,
      network,
      optparse-applicative,
      process,
      sqlite-simple,
      stm,
      streaming-commons,
      tasty,
      tasty-hunit,
      tasty-quickcheck,
      temporary,
      text,
      time,
      toml-parser,
      transformers,
      unix,
      vector,
      wai,
      warp,
    }:
    mkDerivation {
      pname = "akyuu";
      version = "0.5.2.0";
      src = fetchFromGitHub {
        owner = "lillycham";
        repo = "akyuu";
        rev = "11825ad7cb4b78ed16474930986a2ac5ec3558f3"; # v0.5.2.0
        hash = "sha256-Vw9sIk11cfao/D9RfS+qqkpZtY/cBrLT0T8w3bWPPG8=";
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
        filelock
        filepath
        http-types
        network
        optparse-applicative
        process
        sqlite-simple
        stm
        streaming-commons
        text
        time
        toml-parser
        transformers
        unix
        vector
        wai
        warp
      ];
      executableHaskellDepends = [ base ];
      testHaskellDepends = [
        aeson
        base
        base16-bytestring
        bytestring
        containers
        cryptohash-sha256
        directory
        filelock
        filepath
        http-types
        optparse-applicative
        process
        sqlite-simple
        tasty
        tasty-hunit
        tasty-quickcheck
        temporary
        text
        time
        unix
        vector
        wai
      ];
      benchmarkHaskellDepends = [
        aeson
        base
        bytestring
        containers
        directory
        filepath
        text
        time
      ];
      testToolDepends = [
        bash
        coreutils
        git
        zstd
      ];
      description = "A content-addressed memory store for AI agents";
      homepage = "https://github.com/lillycham/akyuu";
      license = lib.licenses.mit;
      mainProgram = "akyuu";
    }
  ) { };
in
# Only the executable: no references to GHC or to the Haskell libraries, so
# the closure is the binary and a few system libraries.
haskell.lib.overrideCabal (haskell.lib.justStaticExecutables (haskell.lib.dontHaddock akyuu))
  (drv: {
    buildTools = (drv.buildTools or [ ]) ++ [
      scdoc
      installShellFiles
      makeWrapper
    ];
    postInstall = (drv.postInstall or "") + ''
      for p in man/*.scd; do scdoc < "$p" > "''${p%.scd}"; done
      installManPage man/akyuu.1 man/akyuu.5
      installShellCompletion --cmd akyuu \
        --bash <($out/bin/akyuu --bash-completion-script $out/bin/akyuu) \
        --zsh <($out/bin/akyuu --zsh-completion-script $out/bin/akyuu) \
        --fish <($out/bin/akyuu --fish-completion-script $out/bin/akyuu)
      wrapProgram $out/bin/akyuu --prefix PATH : ${
        lib.makeBinPath [
          zstd
          git
          bash
          coreutils
          openssh
        ]
      }
    '';
  })
