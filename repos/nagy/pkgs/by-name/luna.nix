{
  lib,
  rustPlatform,
  fetchFromGitHub,
  versionCheckHook,
  nix-update-script,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "luna";
  version = "4.0.3";

  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "goliajp";
    repo = "luna";
    tag = "v${finalAttrs.version}";
    hash = "sha256-rwrXtAy60CjOAEylPywi7zSiuDH7NaJd8lZ3CSFv3Ps=";
  };

  cargoHash = "sha256-3sj1ZTlJtI4A/bGFdIUBRKURKPOOoq3bTGhCciSDY9c=";

  # Only the runtime CLI is packaged; luna-aot needs the workspace and Cargo
  # at runtime, and luna-tools are developer utilities.
  cargoBuildFlags = [
    "--package"
    "luna-jit"
    "--bin"
    "luna"
  ];
  cargoTestFlags = [
    "--package"
    "luna-jit"
    "--lib"
  ];

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;
  versionCheckProgramArg = "-v";

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "A Lua runtime in pure Rust with a Cranelift-backed JIT";
    homepage = "https://github.com/goliajp/luna";
    changelog = "https://github.com/goliajp/luna/releases/tag/v${finalAttrs.version}";
    license = with lib.licenses; [
      mit
      asl20
    ];
    maintainers = with lib.maintainers; [ nagy ];
    mainProgram = "luna";
    platforms = lib.platforms.all;
  };
})
