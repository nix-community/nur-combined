{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchpatch,
  rustPlatform,
  pkg-config,
  openssl,
  diod,
  glibc,
  nodejs-slim,
  python3,
  which,
  nix-update-script,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "litebox";
  version = "0.2.0";
  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "microsoft";
    repo = "litebox";
    tag = "v${finalAttrs.version}";
    hash = "sha256-jqBtFeSRcHl7UQ+LuDJi21EZ0W8lomiP6DPjZ/J8m5w=";
  };

  cargoHash = "sha256-Qk06wonkZMBBvoZhPkXZJ95LPEsd3tFRXXTBEA21hsg=";

  patches = [
    # Without ASLR (as in the Nix sandbox) the kernel relocates guest libraries
    # next to each other, and their syscall trampolines overwrite the neighbour
    ./0001-keep-space-after-relocated-mappings.patch
    # Make the tests work outside of Debian/Ubuntu and with GCC 16
    ./0002-fix-tests-on-nix.patch
  ];

  nativeBuildInputs = [
    pkg-config
    rustPlatform.bindgenHook
  ];

  buildInputs = [
    openssl
  ];

  # The Windows runner only prints an error on Linux and dev_bench is an
  # internal benchmarking harness.
  cargoBuildFlags = [
    "--package=litebox_packager"
    "--package=litebox_runner_linux_userland"
    "--package=litebox_syscall_rewriter"
  ];

  # The OP-TEE runner must be built separately, since feature unification
  # with litebox_runner_linux_userland selects conflicting syscall ABIs.
  postBuild = ''
    cargo build \
      -j "$NIX_BUILD_CORES" \
      --target ${stdenv.hostPlatform.rust.rustcTargetSpec} \
      --offline \
      --profile "$cargoBuildType" \
      --package=litebox_runner_optee_on_linux_userland
  '';

  useNextest = true;
  # Tests use `cfg(debug_assertions)`-gated helpers
  checkType = "debug";

  nativeCheckInputs = [
    diod
    nodejs-slim
    python3
    which
  ];

  # The 9P tests attach to diod as $USER, which must match the build user.
  # Tests compile C programs with `gcc -static`; adding glibc.static to
  # checkInputs would make the Rust test binaries link libc.a as well.
  preCheck = ''
    export USER="$(id -un)"
    export LIBRARY_PATH="${lib.getLib glibc.static}/lib''${LIBRARY_PATH:+:$LIBRARY_PATH}"
  '';

  cargoTestFlags = [
    # Repository lints (copyright headers, ratchets) that walk the source tree
    "--filterset"
    "!package(dev_tests)"
  ];

  # nextest does not accept the `--skip=NAME` form
  checkFlags = [
    # Require a preconfigured TUN device
    "--skip"
    "test_tun"
    # Expects a Debian-style /lib/x86_64-linux-gnu with libselinux
    "--skip"
    "test_runner_with_ls"
    # glibc >= 2.42 implements isatty() with TCGETS2, which LiteBox does not
    # support yet, so the guest Python never sees a terminal
    "--skip"
    "test_runner_with_python_repl_pty"
  ];

  postCheck = ''
    cargo nextest run \
      -j "$NIX_BUILD_CORES" \
      --target ${stdenv.hostPlatform.rust.rustcTargetSpec} \
      --offline \
      --show-progress=none \
      --package=litebox_runner_optee_on_linux_userland
  '';

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Security-focused library OS";
    license = lib.licenses.mit;
    homepage = "https://github.com/microsoft/litebox";
    changelog = "https://github.com/microsoft/litebox/releases/tag/v${finalAttrs.version}";
    platforms = [ "x86_64-linux" ];
    maintainers = [ lib.maintainers.skyesoss ];
  };
})
