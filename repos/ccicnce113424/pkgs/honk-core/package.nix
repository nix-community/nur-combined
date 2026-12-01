{
  lib,
  stdenv,
  rustPlatform,
  rust,
  fetchFromGitHub,
  bpf-linker,
  cmake,
  gitMinimal,
  iproute2,
  makeWrapper,
  ninja,
  symlinkJoin,
  nix-update-script,
  versionCheckHook,
  aws-lc,
  pkg-config,
  sqlite,
  rust-jemalloc-sys,
  withTool ? true,
}:
let
  rustPrebuilt = rust.packages.stable;
  sysroot = symlinkJoin {
    name = "rustc-sysroot-with-libsrc";
    paths = [ rustPrebuilt.rustc-unwrapped ];
    postBuild = ''
      mkdir -p $out/lib/rustlib/src/rust
      ln -s ${rustPlatform.rustLibSrc} $out/lib/rustlib/src/rust/library
    '';
  };
  rustcWithLibSrc = rustPrebuilt.rustc.override { inherit sysroot; };
  bpf-linker-using-llvm = bpf-linker
  # .override {
  #   llvmPackagesForLinker = llvmPackages_23;
  # }
  ;
in
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "honk-core";
  version = "0.1.0-beta.7";
  src = fetchFromGitHub {
    owner = "daeuniverse";
    repo = "honk";
    tag = "v${finalAttrs.version}";
    hash = "sha256-SDrsnFTFgwAVh1s7NpBQ0cLngQBdb0mZg2eNpMTf0oA=";
  };

  # crates/honk-ebpf is excluded from the workspace and pins its own toolchain
  # in crates/honk-ebpf/rust-toolchain.toml, so it has its own Cargo.lock and
  # builds standalone. honk-core's build.rs embeds the resulting object.
  honk-ebpf = stdenv.mkDerivation (finalAttrs': {
    pname = "honk-ebpf";
    inherit (finalAttrs) version src;

    __structuredAttrs = true;
    strictDeps = true;
    dontStrip = true;
    dontPatchELF = true;
    noAuditTmpdir = true;

    cargoRoot = "crates/honk-ebpf";
    cargoDeps = rustPlatform.fetchCargoVendor {
      inherit (finalAttrs')
        pname
        version
        src
        cargoRoot
        ;
      hash = "sha256-IQl1dBhyjAJ5a+ehuid4uJxoxKgrsQx3TtZ9wSYhr7o=";
    };

    nativeBuildInputs = [
      rustPlatform.cargoSetupHook
      bpf-linker-using-llvm
      rustcWithLibSrc
      rustPrebuilt.cargo
    ];

    # `-Z build-std` compiles core under <sysroot>/lib/rustlib/src/rust/library,
    # and path dependencies such as compiler-builtins are canonicalised to
    # rustLibSrc. Both prefixes reach panic locations / debug info, so remap
    # them to one stable tree. Use NIX_RUSTFLAGS, which the nixpkgs rustc
    # wrapper appends: RUSTFLAGS would replace cargo's target-specific
    # rustflags (here `-C debuginfo=2 -C link-arg=--btf`), and it is
    # whitespace-split without shell unquoting.
    env = {
      NIX_RUSTFLAGS = lib.concatStringsSep " " [
        "--remap-path-prefix=${sysroot}=/rustc"
        "--remap-path-prefix=${rustPlatform.rustLibSrc}=/rustc/lib/rustlib/src/rust/library"
      ];
      RUSTC_BOOTSTRAP = "1";
    };

    # `-Z build-std` resolves the standard library's dependencies through the
    # app-level vendored-sources directory, so expose the rust-src vendor
    # subset there. Symlink instead of copying the 2.4G compiler vendor tree;
    # library/vendor already contains exactly the crates std locks.
    postPatch = ''
      for crate in ${rustPlatform.rustLibSrc}/vendor/*; do
        name=$(basename "$crate")
        [ -e "$cargoDepsCopy/source-registry-0/$name" ] ||
          ln -s "$crate" "$cargoDepsCopy/source-registry-0/$name"
      done
    '';

    buildPhase = ''
      runHook preBuild

      pushd crates/honk-ebpf
      cargo build --offline --release -Zbuild-std=core --target bpfel-unknown-none
      popd

      runHook postBuild
    '';

    doCheck = true;

    checkPhase = ''
      runHook preCheck

      # aya refuses objects without .BTF ("no BTF parsed for object")
      readelf -S crates/honk-ebpf/target/bpfel-unknown-none/release/honk-ebpf | grep -q '\.BTF'

      runHook postCheck
    '';

    installPhase = ''
      runHook preInstall

      install -Dm444 crates/honk-ebpf/target/bpfel-unknown-none/release/honk-ebpf $out/honk-ebpf

      runHook postInstall
    '';
  });

  cargoHash = "sha256-DzVEg+CUkbfq0i5oidq5VNc1InPC6Gf/Vqee2TJ2Um8=";

  __structuredAttrs = true;
  strictDeps = true;

  # `[profile.release] strip = true` does not survive nixpkgs' auditable-cargo
  # link post-processing, and the default fixup strip only removes debug info
  # (-S). Strip symbols too (~7.7 MiB); same hook as nixos-init/userborn.
  stripAllList = [ "bin" ];

  # `native-ui` would embed a doona build (HONK_DOONA_DIR) into the binary;
  # the UI is served from the doona-web package via `ui: <directory>` instead.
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

  # boring-sys builds its vendored crypto library through cmake; on the
  # vendored sources at 8 jobs the ninja generator beats the default Unix
  # Makefiles one for its crypto+ssl targets (42.7s -> 27.7s). Only ninja
  # needs guarding: buildRustPackage sets configurePhase itself, while
  # buildPhase/checkPhase/installPhase come from the cargo hooks and ninja's
  # setup hook would otherwise claim them first.
  dontUseNinjaBuild = true;
  dontUseNinjaCheck = true;
  dontUseNinjaInstall = true;

  # honk-core's build.rs stamps HONK_VERSION from the release ref
  env.GITHUB_REF = "refs/tags/v${finalAttrs.version}";

  # boring-sys reaches cmake through cmake-rs, which forwards this to `cmake -G`.
  env.CMAKE_GENERATOR = "Ninja";

  preBuild = ''
    # honk-core's build.rs embeds the eBPF object and rejects one that is stale
    # or not stamped with the toolchain pin of crates/honk-ebpf.
    objDir=crates/honk-ebpf/target/bpfel-unknown-none/release
    mkdir -p $objDir
    cp ${finalAttrs.honk-ebpf}/honk-ebpf $objDir/honk-ebpf
    channel=$(sed -n 's/^channel *= *"\(.*\)"/\1/p' crates/honk-ebpf/rust-toolchain.toml)
    printf %s "$channel" > $objDir/honk-ebpf.toolchain
    touch $objDir/honk-ebpf $objDir/honk-ebpf.toolchain
  '';

  # Installed as honk-core.service — the name doona's restart notice uses.
  # The NixOS module consumes it through systemd.packages.
  postInstall = ''
    install -Dm444 install/honk-core.service $out/lib/systemd/system/honk-core.service
  '';

  # honk-tool's `diagnose` shells out to `ip netns exec`; keep iproute2 on
  # its PATH so the subcommand works in a bare environment. The module adds
  # the deployment-specific DAE_LOCATION_ASSET on top of this wrapper.
  postFixup = lib.optionalString withTool ''
    wrapProgram $out/bin/honk-tool \
      --prefix PATH : "${lib.makeBinPath [ iproute2 ]}"
  '';

  # The test suite exercises eBPF, network namespaces and live endpoints
  # (see the upstream Justfile's test-* recipes).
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
