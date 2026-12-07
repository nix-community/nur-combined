{
  lib,
  rustPlatform,
  python3,
  src,
  version,
}:

rustPlatform.buildRustPackage {
  pname = "kar-recomp-rust-accel";
  inherit src version;

  sourceRoot = "${src.name}/rust";

  cargoLock.lockFile = "${src}/rust/Cargo.lock";

  nativeBuildInputs = [
    python3
  ];

  env.PYO3_USE_ABI3_FORWARD_COMPATIBILITY = "1";

  # cdylib PyO3 extension crates reference Python C API symbols resolved at import time.
  doCheck = false;

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/lib"
    install -Dm755 target/*/release/libns2_sm86.so "$out/lib/ns2_sm86.so"
    install -Dm755 target/*/release/libns2_recomp.so "$out/lib/ns2_recomp.so"
    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
        runHook preInstallCheck
        PYTHONPATH="$out/lib" python3 -c "
    import ns2_sm86, ns2_recomp
    assert hasattr(ns2_sm86, 'Decoder')
    assert hasattr(ns2_recomp, 'EmitContext')
    print('verified ns2_sm86 and ns2_recomp')
    "
        runHook postInstallCheck
  '';

  meta = {
    description = "Native Rust PyO3 accelerators (ns2_sm86, ns2_recomp) for kar-recomp";
    homepage = "https://gitlab.com/gooner-team/kar-recomp";
    license = lib.licenses.mit;
    platforms = [ "x86_64-linux" ];
  };
}
