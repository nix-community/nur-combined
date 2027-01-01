{
  lib,
  stdenv,
  fetchFromGitHub,
  rustPlatform,
  getopt,
  llvmPackages,
  nix-update-script,
  nixosTests,
  testers,
  validatePkgConfig,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "libpathrs";
  version = "0.2.7";
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "cyphar";
    repo = "libpathrs";
    tag = "v${finalAttrs.version}";
    hash = "sha256-cbSi3Od7wESQxnZRDSvtloBUCTOeAA7YR8pt6qJRJn8=";
  };

  cargoHash = "sha256-BWNNmFSEwHYBz1qfSXKzp8OvtXgcLDz1W+yvw9PYrgU=";

  nativeBuildInputs = [
    getopt
    # build.rs links the cdylib with -fuse-ld=lld
    llvmPackages.bintools
  ];

  env.RUSTFLAGS = "-C panic=abort";

  buildPhase = ''
    runHook preBuild

    LIBPATHRS_CAPI_BUILDMODE=cdylib cargo rustc \
      -j "$NIX_BUILD_CORES" \
      --offline \
      --target ${stdenv.hostPlatform.rust.rustcTargetSpec} \
      --profile release \
      --features capi \
      --lib \
      --crate-type cdylib

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    bash ./install.sh \
      --prefix="$out" \
      --libdir="$out/lib" \
      --disable-static \
      --rust-target=${stdenv.hostPlatform.rust.cargoShortTarget}

    runHook postInstall
  '';

  # The tests create setgid directories, which the build sandbox forbids. They
  # run in passthru.tests.nixos instead.
  doCheck = false;

  nativeInstallCheckInputs = [
    validatePkgConfig
  ];
  doInstallCheck = true;

  passthru = {
    updateScript = nix-update-script { };
    tests = {
      pkg-config = testers.hasPkgConfigModules {
        package = finalAttrs.finalPackage;
      };
      nixos = nixosTests.libpathrs;
    };
  };

  meta = {
    description = "Safe path resolution within untrusted directories";
    license = lib.licenses.OR [
      lib.licenses.mpl20
      lib.licenses.lgpl3Plus
    ];
    homepage = "https://github.com/cyphar/libpathrs";
    maintainers = [ lib.maintainers.skyesoss ];
    platforms = lib.platforms.linux;
    pkgConfigModules = [ "pathrs" ];
  };
})
