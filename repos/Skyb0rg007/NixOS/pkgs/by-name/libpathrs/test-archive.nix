# Test binaries for `cargo nextest run --archive-file`, see hack/rust-tests.sh
{
  lib,
  cargo-nextest,
  libpathrs,
  extraFeatures ? [ ],
}:
let
  features = [
    "capi"
    "_test_race"
  ]
  ++ extraFeatures;
in
libpathrs.overrideAttrs (prevAttrs: {
  pname = "libpathrs-test-archive";

  nativeBuildInputs = prevAttrs.nativeBuildInputs ++ [ cargo-nextest ];

  # Tests can't be built with panic=abort. `--cfg nextest` tells them that each
  # one runs in its own process.
  env = prevAttrs.env // {
    RUSTFLAGS = "--cfg nextest";
  };

  buildPhase = ''
    runHook preBuild

    cargo nextest archive \
      --offline \
      --workspace \
      --features=${lib.concatStringsSep "," features} \
      --archive-file tests.tar.zst

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    install -Dm644 -t $out tests.tar.zst

    runHook postInstall
  '';

  doInstallCheck = false;
})
