{
  lib,
  stdenv,
  rustPlatform,
  ebpfRustPlatform ? rustPlatform,
  cargo,
  rustc,
  fetchFromGitHub,
  bpf-linker,
  cmake,
  gitMinimal,
  iproute2,
  makeWrapper,
  ninja,
  nix-update-script,
  versionCheckHook,
  aws-lc,
  pkg-config,
  sqlite,
  rust-jemalloc-sys,
  withTool ? true,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "honk-core";
  version = "0.1.0-beta.8";
  src = fetchFromGitHub {
    owner = "daeuniverse";
    repo = "honk";
    tag = "v${finalAttrs.version}";
    hash = "sha256-JEaJnjV4dro6gBapDr7Nq71KUaIDQ3zDpdTO5LvB6t4=";
  };

  # crates/honk-ebpf is outside the workspace with its own toolchain and Cargo.lock
  honk-ebpf = stdenv.mkDerivation (finalAttrs': {
    pname = "honk-ebpf";
    inherit (finalAttrs) version src;

    __structuredAttrs = true;
    strictDeps = true;
    # Fixup must not strip or patchelf the eBPF objects
    dontFixup = true;

    cargoRoot = "crates/honk-ebpf";
    cargoDeps = ebpfRustPlatform.fetchCargoVendor {
      inherit (finalAttrs')
        pname
        version
        src
        cargoRoot
        ;
      hash = "sha256-1LXe/083TMQlmdyS8gIKzrCdbHEolvGOdI6EWSOwVhY=";
    };

    nativeBuildInputs = [
      ebpfRustPlatform.cargoSetupHook
      cargo
      rustc
      bpf-linker
    ];

    # -Z build-std paths reach debug info and panic locations, so remap rustLibSrc
    # NIX_RUSTFLAGS appends to cargo's target rustflags while RUSTFLAGS replaces them
    env = {
      __CARGO_TESTS_ONLY_SRC_ROOT = ebpfRustPlatform.rustLibSrc;
      NIX_RUSTFLAGS = "--remap-path-prefix=${ebpfRustPlatform.rustLibSrc}=/";
      RUSTC_BOOTSTRAP = "1";
    };

    # -Z build-std resolves std deps through vendored-sources, so symlink the rust-src subset
    postPatch = ''
      for crate in ${ebpfRustPlatform.rustLibVendorSrc}/*; do
        name=$(basename "$crate")
        [ -e "$cargoDepsCopy/source-registry-0/$name" ] ||
          ln -s "$crate" "$cargoDepsCopy/source-registry-0/$name"
      done
    '';

    buildPhase = ''
      runHook preBuild

      export CARGO_TARGET_DIR="$PWD/crates/honk-ebpf/target"
      pushd crates/honk-ebpf
      cargo build --release -Zbuild-std=core --target bpfel-unknown-none \
        --bin honk-ebpf --bin honk-host --bin honk-tun
      popd

      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall

      objDir=crates/honk-ebpf/target/bpfel-unknown-none/release
      sysroot=$(rustc --print sysroot)
      host=$(rustc --print host-tuple)
      objcopy="$sysroot/lib/rustlib/$host/bin/rust-objcopy"

      install -d "$out"
      for name in honk-ebpf honk-host honk-tun; do
        "$objcopy" --strip-debug "$objDir/$name" "$out/$name"
        chmod 444 "$out/$name"
      done

      runHook postInstall
    '';

    doInstallCheck = true;
    installCheckPhase = ''
      runHook preInstallCheck

      for name in honk-ebpf honk-host honk-tun; do
        readelf -SW "$out/$name" | grep -Eq '[[:space:]]\.BTF[[:space:]]+PROGBITS'
      done

      runHook postInstallCheck
    '';
  });

  cargoHash = "sha256-LFdWmwWBvBlq3RrqCp/R4qTNNVhezofB0cGT3cudzwA=";

  __structuredAttrs = true;
  strictDeps = true;

  # Cargo's release strip does not survive auditable-cargo and fixup removes only debug info
  # Strip symbols too (~7.7 MiB)
  stripAllList = [ "bin" ];

  # build.rs runs ci/ebpf-objects.sh but only checks its exit status
  # Objects come from honk-ebpf via HONK_*_EBPF_OBJECT, so blank the script
  postPatch = ''
    rm -f ci/ebpf-objects.sh
    : > ci/ebpf-objects.sh
  '';

  # native-ui would embed doona via HONK_DOONA_DIR, so the UI comes from doona-web instead
  buildFeatures = [
    "honk-core/ebpf"
    "honk-core/native-api"
  ];
  cargoBuildFlags = [
    "--package"
    "honk-core"
  ]
  ++ lib.optional withTool [
    "--package"
    "honk-tool"
  ];

  nativeBuildInputs = [
    cmake
    gitMinimal
    ninja
    pkg-config
    rustPlatform.bindgenHook
  ]
  ++ lib.optionals withTool [ makeWrapper ];

  buildInputs = [
    aws-lc
    sqlite
    rust-jemalloc-sys
  ];

  # boring-sys builds vendored crypto through cmake, where ninja beats make
  # Keep ninja's setup hook off cargo-hook phases as buildRustPackage owns configurePhase
  dontUseNinjaBuild = true;
  dontUseNinjaCheck = true;
  dontUseNinjaInstall = true;

  # build.rs stamps HONK_VERSION from the release ref
  env = {
    GITHUB_REF = "refs/tags/v${finalAttrs.version}";
    HONK_EBPF_OBJECT = "${finalAttrs.honk-ebpf}/honk-ebpf";
    HONK_HOST_EBPF_OBJECT = "${finalAttrs.honk-ebpf}/honk-host";
    HONK_TUN_EBPF_OBJECT = "${finalAttrs.honk-ebpf}/honk-tun";
    # cmake-rs passes this to cmake -G
    CMAKE_GENERATOR = "Ninja";
  };

  # doona's restart notice and the module's systemd.packages expect honk-core.service
  postInstall = ''
    install -Dm444 install/honk-core.service $out/lib/systemd/system/honk-core.service
  '';

  # honk-tool diagnose runs ip netns exec, so keep iproute2 on PATH
  postFixup = lib.optionalString withTool ''
    wrapProgram $out/bin/honk-tool \
      --prefix PATH : "${lib.makeBinPath [ iproute2 ]}"
  '';

  # Upstream tests need eBPF, network namespaces and live endpoints
  doCheck = false;

  doInstallCheck = true;
  nativeInstallCheckInputs = [ versionCheckHook ];

  passthru = {
    inherit withTool;
    inherit (finalAttrs) honk-ebpf;
    updateScript = nix-update-script {
      extraArgs = [
        "--use-github-releases"
        "--version=unstable"
        "--version-regex"
        "^v(.+)$"
        "--subpackage"
        "honk-ebpf"
      ];
    };
  };

  meta = {
    description = "eBPF-based proxy with a Clash API, inspired by dae and sing-box";
    homepage = "https://github.com/daeuniverse/honk";
    license = lib.licenses.gpl3Only;
    maintainers = with lib.maintainers; [ ccicnce113424 ];
    mainProgram = "honk-core";
    platforms = lib.platforms.linux;
  };
})
