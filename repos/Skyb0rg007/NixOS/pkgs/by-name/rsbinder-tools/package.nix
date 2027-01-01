{
  fetchFromGitHub,
  lib,
  rustPlatform,
  stdenv,
  testers,
  nix-update-script,
}:
let
  # The tutorial programs from example-hello. Its other binaries are
  # harnesses that need real Android libbinder on a device or emulator.
  exampleBins = [
    "authz_client"
    "authz_service"
    "gateway_service"
    "hello_async_client"
    "hello_async_service"
    "hello_callback_demo"
    "hello_client"
    "hello_service"
    "rpc_hello_client"
    "rpc_hello_service"
    "serde_demo"
    "shm_client"
    "shm_service"
    "unified_client"
    "unified_service"
  ];
in
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "rsbinder-tools";
  version = "0.14.0";
  __structuredAttrs = true;

  outputs = [
    "out"
    "examples"
  ];

  src = fetchFromGitHub {
    owner = "hiking90";
    repo = "rsbinder";
    tag = "v${finalAttrs.version}";
    hash = "sha256-u/io8fX+GFki5gV6cltKkbFZtCuU2uZu/UqDIhk+js8=";
  };

  cargoHash = "sha256-Zoy+dVb/+V9ls86dQx8ug0XCims7lZ2n1SaXVz1TAm0=";

  cargoBuildFlags = [
    "--package=rsbinder-tools"
  ];

  # Built separately so that example-hello's rsbinder features (rpc,
  # android_10_plus) are not unified into the rsbinder-tools binaries.
  postBuild = ''
    cargo build \
      -j "$NIX_BUILD_CORES" \
      --target ${stdenv.hostPlatform.rust.rustcTargetSpec} \
      --offline \
      --profile "$cargoBuildType" \
      --package=example-hello \
      --features=rpc \
      ${lib.concatMapStringsSep " " (bin: "--bin=${bin}") exampleBins}
  '';

  checkFlags = [
    # These tests require a mounted binderfs
    "--skip=test_client::"
    "--skip=test_sm::"
    "--skip=process_state::"
    "--skip=binderfs::tests::test_add_device"
    "--skip=tests::process_state"
    "--skip=thread_state::tests::"
    "--skip=shell::tests::a_handler_error_is_the_result_and_fails_the_call_only_without_a_receiver"
    "--skip=shell::tests::a_handler_opens_files_through_the_caller"
    "--skip=shell::tests::a_handler_reads_stdin_writes_both_outputs_and_picks_the_code"
    "--skip=shell::tests::a_handler_that_panics_sends_minus_one"
    "--skip=shell::tests::a_request_without_three_descriptors_is_refused"
    "--skip=shell::tests::args_stop_at_the_end_of_the_data"
    "--skip=shell::tests::open_file_without_a_callback_is_invalid_operation"
    "--skip=shell::tests::the_default_handler_writes_its_notice_and_answers_invalid_operation"
    "--skip=shell::tests::the_descriptors_are_closed_when_the_result_arrives"
    # Spawns /bin/sleep, which the build sandbox lacks
    "--skip=config::activation::tests::an_exec_child_is_terminated_when_its_spawning_thread_ends"
  ];

  postInstall = ''
    mkdir -p "$examples/bin"
    mv -t "$examples/bin" ${lib.concatMapStringsSep " " (bin: "\"$out/bin/${bin}\"") exampleBins}
  '';

  passthru.updateScript = nix-update-script { };
  passthru.tests.rsb_hub-version = testers.testVersion {
    package = finalAttrs.finalPackage;
    command = "rsb_hub --version";
  };
  passthru.tests.rsb_device-version = testers.testVersion {
    package = finalAttrs.finalPackage;
    command = "rsb_device --version";
  };
  passthru.tests.rsb-version = testers.testVersion {
    package = finalAttrs.finalPackage;
    command = "rsb --version";
  };

  meta = {
    description = "CLI tools for Binder IPC on Linux";
    longDescription = ''
      rsbinder-tools provides three tools:

      rsb_device is a utility for initializing the Linux binder
      environment and creating binder device files.

      rsb_hub is a comprehensive service manager for Linux that replaces
      Android's service_manager functionality.

      rsb queries a running rsb_hub, like Android's service and dumpsys.
    '';
    homepage = "https://github.com/hiking90/rsbinder";
    changelog = "https://github.com/hiking90/rsbinder/releases/tag/${finalAttrs.src.tag}";
    license = lib.licenses.asl20;
    platforms = lib.platforms.linux;
    maintainers = [ lib.maintainers.skyesoss ];
  };
})
