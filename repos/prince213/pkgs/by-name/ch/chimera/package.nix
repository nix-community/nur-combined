{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
  rustPlatform,

  # nativeBuildInputs
  rustc,
}:

buildNpmPackage (finalAttrs: {
  pname = "chimera";
  version = "0-unstable-2026-12-02";

  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "jamesondh";
    repo = "chimera-vocal-synth";
    rev = "bd269c5d13e9dd04c099eec5fff769ccc5f52c43";
    hash = "sha256-T8eFuPqXFbsColLNmD0WbHiZM2PjRibz7w+zcZCWZK8=";
  };

  postPatch = ''
    cp ${./package-lock.json} package-lock.json
  '';

  npmDepsFetcherVersion = 2;
  npmDepsHash = "sha256-TLZid9P6JvF6glp3wsa/E4bqhWqRkHGDdj2aBpqDc5M=";

  buildPhase = ''
    runHook preBuild

    cp ${finalAttrs.passthru.wasm} src/wasm/chimera.wasm
    npm exec -- vite build --sourcemap false

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p $out/share
    cp -r dist $out/share/chimera

    runHook postInstall
  '';

  passthru = {
    wasm = rustPlatform.buildRustPackage {
      pname = finalAttrs.pname + "-wasm";
      inherit (finalAttrs) version src;

      __structuredAttrs = true;

      cargoHash = "sha256-pG2wYphXvtQd/XCVXGgA3npN/0C1CQ65JZrbaGtLEyE=";

      nativeBuildInputs = [ rustc.llvmPackages.lld ];

      buildPhase = ''
        runHook preBuild

        cargo build -j "$NIX_BUILD_CORES" --target wasm32-unknown-unknown --offline --profile release -p chimera-wasm

        runHook postBuild
      '';

      doCheck = false;

      installPhase = ''
        runHook preInstall

        cp target/wasm32-unknown-unknown/release/chimera_wasm.wasm $out

        runHook postInstall
      '';
    };
  };

  meta = {
    description = "Physical-modeling voice synthesizer";
    homepage = "https://www.chimera.audio/";
    downloadPage = "https://github.com/jamesondh/chimera-vocal-synth";
    license = with lib.licenses; [
      # public/data/MANDARIN-PINYIN-LICENSE.txt
      mit
      # public/data/CMUDICT-LICENSE.txt
      bsd2
      # public/fonts/AVHERSHEY-LICENSE.txt
      cc0
      # public/fonts/OFL.txt
      ofl
    ];
    maintainers = with lib.maintainers; [ prince213 ];
  };
})
