# Built from source.
{
  lib,
  stdenv,
  rustPlatform,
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
  doona-web,
  pkg-config,
  sqlite,
  rust-jemalloc-sys,
  withTool ? true,
}:

let
  # The nixpkgs rust-src package ships the standard library vendor tree here.
  rustLibVendorSrc = rustPlatform.rustLibSrc + "/vendor";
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
    # The output is an eBPF object: strip/patchelf/audit-tmpdir must not touch
    # it. Skip the whole fixup phase rather than each individual step.
    dontFixup = true;

    cargoRoot = "crates/honk-ebpf";
    cargoDeps = rustPlatform.fetchCargoVendor {
      inherit (finalAttrs') pname version src cargoRoot;
      hash = "sha256-IQl1dBhyjAJ5a+ehuid4uJxoxKgrsQx3TtZ9wSYhr7o=";
    };

    nativeBuildInputs = [
      rustPlatform.cargoSetupHook
      cargo
      rustc
      bpf-linker
    ];

    # `-Z build-std` compiles core under <sysroot>/lib/rustlib/src/rust/library,
    # and path dependencies such as compiler-builtins are canonicalised to
    # rustLibSrc. Both prefixes reach panic locations / debug info, so remap
    # them to one stable tree. Use NIX_RUSTFLAGS, which the nixpkgs rustc
    # wrapper appends: RUSTFLAGS would replace cargo's target-specific
    # rustflags (here `-C debuginfo=2 -C link-arg=--btf`), and it is
    # whitespace-split without shell unquoting.
    env = {
      __CARGO_TESTS_ONLY_SRC_ROOT = rustPlatform.rustLibSrc;
      NIX_RUSTFLAGS = "--remap-path-prefix=${rustPlatform.rustLibSrc}=/";
      RUSTC_BOOTSTRAP = "1";
    };

    # `-Z build-std` resolves the standard library's dependencies through the
    # app-level vendored-sources directory, so expose the rust-src vendor
    # subset there. Symlink instead of copying the compiler vendor tree;
    # library/vendor already contains exactly the crates std locks.
    postPatch = ''
      for crate in ${rustLibVendorSrc}/*; do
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
  # (-S). Strip symbols too.
  stripAllList = [ "bin" ];

  # `native-ui` embeds doona and doona lite from HONK_DOONA_DIR.
  buildFeatures = [
    "honk-core/ebpf"
    "honk-core/native-ui"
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
  # Makefiles one for its crypto+ssl targets. Only ninja needs guarding:
  # buildRustPackage sets configurePhase itself, while buildPhase/checkPhase/
  # installPhase come from the cargo hooks and ninja's setup hook would
  # otherwise claim them first.
  dontUseNinjaBuild = true;
  dontUseNinjaCheck = true;
  dontUseNinjaInstall = true;

  # honk-core's build.rs stamps HONK_VERSION from the release ref.
  env.GITHUB_REF = "refs/tags/v${finalAttrs.version}";

  # Embed the standard and lite doona editions; `doona-web` keeps the two
  # directories as siblings under share/.
  env.HONK_DOONA_DIR = "${doona-web}/share/doona";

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

  # Ship the upstream unit for users enabling it through systemd.packages.
  # services.honkCore defines its own honk-core.service with NixOS paths.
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

  # The test suite exercises eBPF, network namespaces and live endpoints.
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
    mainProgram = "honk-core";
    platforms = lib.platforms.linux;
  };
})
