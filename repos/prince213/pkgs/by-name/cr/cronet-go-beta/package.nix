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
  version = "154.0.8037.49-2-unstable-2026-12-19";

  src = previousAttrs.src.override {
    rev = "4d581a50db8b96584a274cf4e830baae04767b3a";
    hash = "sha256-1vLg3VVybw1AIAjmfd3eotCIScft/VPduQRGVHBFEZE=";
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
