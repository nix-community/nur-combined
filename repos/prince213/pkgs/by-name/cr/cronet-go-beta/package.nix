{
  lib,
  cronet-go,
  replaceVars,
  stdenvNoCC,

  # buildInputs
  darwin,
}:

cronet-go.overrideAttrs (previousAttrs: {
  pname = previousAttrs.pname + "-beta";
  version = "154.0.8037.49-2-unstable-2026-12-13";

  src = previousAttrs.src.override {
    rev = "77382008f8ba4fcb86da1e58c5b4a9d053ca122e";
    hash = "sha256-n4Kq5za1rTvcPiZUCfBRSslK3j/X6r1LIjvqEfFFfJI=";
  };

  patches = [
    ./cflags.patch
  ]
  ++ lib.optional stdenvNoCC.hostPlatform.isDarwin (
    replaceVars ./libresolv.patch {
      libresolv = lib.getInclude darwin.libresolv;
    }
  );

  passthru = previousAttrs.passthru // {
    build-naive = previousAttrs.passthru.build-naive.overrideAttrs {
      vendorHash = "sha256-2xFu6wpPJKlDGlUrTqjV8svybG3kcpXd1NBV9pmZoYM=";
    };
  };
})
