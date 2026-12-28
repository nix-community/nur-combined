{
  lib,
  stdenv,
  steamacSrc,
  libkrunVersion,
  libkrunSrc,
  libepoxy,
  virglrenderer,
  rustc,
  cargo,
  rustPlatform,
  pkg-config,
  applyPatches,
  fetchurl,
  runCommand,
}:

let
  patchDir = "${steamacSrc}/host/libkrun/patches";

  patches = lib.sort (a: b: a < b) (
    builtins.filter (p: lib.hasSuffix ".patch" p) (lib.filesystem.listFilesRecursive patchDir)
  );

  # Upstream extracts this checksum-verified crate into src/rutabaga_gfx and
  # patches it before building libkrun.
  rutabagaVersion = "0.1.90";
  rutabagaSrc = fetchurl {
    url = "https://static.crates.io/crates/rutabaga_gfx/rutabaga_gfx-${rutabagaVersion}.crate";
    hash = "sha256-cMt9SP2aa2EjBIJhMN+h13f0wxqVbULxpARdJMfdFy8=";
  };

  patchedSrc = applyPatches {
    src = runCommand "libkrun-steamac-${libkrunVersion}-src" { } ''
      cp -R ${libkrunSrc} $out
      chmod -R u+w $out
      mkdir -p $out/src/rutabaga_gfx
      tar xf ${rutabagaSrc} -C $out/src/rutabaga_gfx --strip-components=1
    '';
    inherit patches;
  };

  cargoDeps = rustPlatform.fetchCargoVendor {
    name = "libkrun-cargo-deps";
    src = patchedSrc;
    hash = "sha256-7SOPm8YgBX3t8ET7vDwqtRPj6H+N0+Nei49DobwaYlE=";
  };
in

stdenv.mkDerivation (finalAttrs: {
  pname = "libkrun-steamac";
  version = libkrunVersion;

  src = patchedSrc;

  nativeBuildInputs = [
    cargo
    rustc
    pkg-config
    rustPlatform.bindgenHook
  ];

  buildInputs = [
    libepoxy
    virglrenderer
  ];

  dontConfigure = true;

  # codesign and install_name_tool come from the host Xcode command line tools.
  __noChroot = true;

  preBuild = ''
    export CARGO_HOME=$TMPDIR/cargo-home
    mkdir -p .cargo
    # fetchCargoVendor writes the source-replacement config; point it at the
    # store copy of the vendored crates.
    printf '\n' >> .cargo/config.toml
    sed "s|@vendor@|${cargoDeps}|g" "${cargoDeps}/.cargo/config.toml" >> .cargo/config.toml
    printf '\n' >> .cargo/config.toml

    export CARGO_NET_OFFLINE=true
    # Do not fall back to Homebrew/global pkg-config paths.
    export PKG_CONFIG_PATH="${virglrenderer}/lib/pkgconfig:${libepoxy}/lib/pkgconfig"
    export PKG_CONFIG_LIBDIR="$PKG_CONFIG_PATH"
    export MACOSX_DEPLOYMENT_TARGET=15.0
    # No rustc strip: its llvm-objcopy debuginfo strip leaves
    # LC_SYMTAB.stroff 4-byte aligned, which dyld rejects for macOS 27 SDK
    # images (rust-lang/rust#157750).
    export CARGO_PROFILE_RELEASE_STRIP=false
  '';

  buildPhase = ''
    runHook preBuild
    cargo build --release --locked -p libkrun \
      --features blk,net,gpu-virglrenderer,input,snd,ffi
    make PREFIX="$out" libkrun.pc
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    export PATH="/usr/bin:/bin:/usr/sbin:/sbin:$PATH"
    mkdir -p "$out/lib/pkgconfig" "$out/include"
    cp target/release/libkrun.dylib "$out/lib/libkrun.2.dylib"
    install_name_tool -id @rpath/libkrun.2.dylib "$out/lib/libkrun.2.dylib"
    codesign --force -s - "$out/lib/libkrun.2.dylib"
    ln -sf libkrun.2.dylib "$out/lib/libkrun.dylib"
    cp libkrun.pc "$out/lib/pkgconfig/"
    cp include/libkrun.h include/libkrun_steamac_gpu.h "$out/include/"
    runHook postInstall
  '';

  dontFixup = true;

  passthru.cargoDeps = cargoDeps;

  meta = {
    description = "Lightweight VMM library used by the Steamac launcher";
    homepage = "https://github.com/libkrun/libkrun";
    license = lib.licenses.asl20;
    platforms = [ "aarch64-darwin" ];
  };
})
