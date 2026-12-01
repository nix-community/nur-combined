{
  sources,
  version,
  lib,
  stdenv,
  symlinkJoin,
  rustc,
  rustPlatform,
  cargo,
  removeReferencesTo,
}:
let
  sysroot = symlinkJoin {
    name = "rustc-with-lib-src";
    paths = [ rustc.unwrapped ];
    postBuild = ''
      mkdir -p $out/lib/rustlib/src/rust
      ln -s ${rustPlatform.rustLibSrc} $out/lib/rustlib/src/rust/library
    '';
  };
  rustcWithLibSrc = rustc.override { inherit sysroot; };
  uefiTarget = "${stdenv.hostPlatform.rust.platform.arch}-unknown-uefi";
in
stdenv.mkDerivation {
  inherit (sources) pname src;
  inherit version;

  nativeBuildInputs = [
    rustcWithLibSrc
    cargo
    rustPlatform.cargoSetupHook
    rustc.llvmPackages.lld
    removeReferencesTo
  ];

  cargoDeps = rustPlatform.importCargoLock sources.cargoLock."Cargo.lock";

  strictDeps = true;
  __structuredAttrs = true;

  # `-Z build-std` resolves the standard library's dependencies through the
  # app-level vendored-sources directory, so expose the rust-src vendor subset
  # there. Symlink instead of copying; library/vendor already contains exactly
  # the crates the std workspace locks, unlike the 2.4G compiler vendor tree.
  postPatch = ''
    for crate in ${rustPlatform.rustLibSrc}/vendor/*; do
      name=$(basename "$crate")
      [ -e "$cargoDepsCopy/$name" ] || ln -s "$crate" "$cargoDepsCopy/$name"
    done
  '';

  # `-Z build-std` is a nightly feature; RUSTC_BOOTSTRAP lets the stable
  # toolchain accept it (same trick as nixpkgs' eBPF/wasm packages).
  env.RUSTC_BOOTSTRAP = 1;

  buildPhase = ''
    runHook preBuild

    cargo build --release --target ${uefiTarget} -Z build-std=core

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    install -Dm644 target/${uefiTarget}/release/reboot-to-windows.efi $out/reboot-to-windows.efi

    # build-std bakes its sysroot path into panic location strings; scrub the
    # store hash so the rustc closure does not leak into the system closure.
    remove-references-to -t ${sysroot} -t ${rustPlatform.rustLibSrc} \
      $out/reboot-to-windows.efi

    runHook postInstall
  '';

  meta = {
    description = "EFI stub for reboot to windows";
    homepage = "https://github.com/ccicnce113424/reboot-to-windows";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ ccicnce113424 ];
  };
}
