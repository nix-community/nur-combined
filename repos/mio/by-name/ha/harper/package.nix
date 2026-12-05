{
  lib,
  stdenv,
  rustPlatform,
  fetchFromGitHub,
  installShellFiles,
  pkg-config,
  zstd,
  nix-update-script,
}:

rustPlatform.buildRustPackage rec {
  pname = "harper";
  version = "3.3.0";

  src = fetchFromGitHub {
    owner = "Automattic";
    repo = "harper";
    tag = "v${version}";
    hash = "sha256-K8vtXq3Zf7PKsFZoErXA6zs5yIhqlzFk1E9W0dLrcC0=";
  };

  cargoHash = "sha256-xL6O9bWa4YjepFD9moXqQveF8QqQzYzHqc/Z36S1Fag=";

  # The workspace also contains harper-wasm, the browser plugin and the
  # Tauri desktop app; a command line install only needs the language server
  # and the CLI.
  cargoBuildFlags = [
    "--package=harper-cli"
    "--package=harper-ls"
  ];

  cargoTestFlags = [
    "--package=harper-cli"
    "--package=harper-ls"
  ];

  nativeBuildInputs = [
    installShellFiles
    pkg-config
  ];

  # harper-core links the system zstd through pkg-config.
  buildInputs = [ zstd ];

  postInstall = lib.optionalString (stdenv.buildPlatform.canExecute stdenv.hostPlatform) ''
    installShellCompletion --cmd harper-cli \
      --bash <($out/bin/harper-cli completion bash) \
      --fish <($out/bin/harper-cli completion fish) \
      --zsh <($out/bin/harper-cli completion zsh)
  '';

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Grammar checker for developers";
    longDescription = ''
      Harper is an offline grammar and spelling checker. This package installs
      the `harper-ls` language server, which editors and IDEs talk to, and the
      `harper-cli` command line linter.
    '';
    homepage = "https://github.com/Automattic/harper";
    changelog = "https://github.com/Automattic/harper/releases/tag/v${version}";
    license = lib.licenses.asl20;
    mainProgram = "harper-ls";
    platforms = lib.platforms.unix;
  };
}
