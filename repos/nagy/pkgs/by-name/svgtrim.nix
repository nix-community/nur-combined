{
  lib,
  rustPlatform,
  fetchFromGitHub,
  versionCheckHook,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "svgtrim";
  version = "0.1.1";

  src = fetchFromGitHub {
    owner = "balx";
    repo = "svgtrim";
    tag = "v${finalAttrs.version}";
    hash = "sha256-EEQZVCsfJ26Uj9/Q7Ttp3fUZq7x/OK4YoFhEdSL4Jlc=";
  };

  # No dependencies: the XML parser, CSS engine and CLI argument parsing are
  # all written in-tree.
  cargoHash = "sha256-eIpfIY6PKzQfSDHw4FYobLYS1/Tw3+rrnKDMGGNYgd0=";

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;

  meta = {
    description = "Rust port of svgo: same output, much faster";
    longDescription = ''
      Runs svgo's preset-default plugin pipeline and produces byte-identical
      output. The XML parser, CSS parser and minifier, selector engine, number
      formatting and argument parsing are hand-written ports, so the shipped
      binary has no runtime dependencies.
    '';
    homepage = "https://github.com/balx/svgtrim";
    changelog = "https://github.com/balx/svgtrim/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ nagy ];
    mainProgram = "svgtrim";
  };
})
