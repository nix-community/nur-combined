{
  lib,
  fetchFromGitHub,
  rustPlatform,

  # nativeCheckInputs
  util-linux,

  # nativeInstallCheckInputs
  versionCheckHook,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "rustledger";
  version = "0.25.0";

  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "rustledger";
    repo = "rustledger";
    tag = "v${finalAttrs.version}";
    hash = "sha256-tZQr+S/bC5uwW2V6gx7OAkjysZuyMST2JzhcW6+05NI=";
  };

  cargoHash = "sha256-A1zHb/aoGzT3yx8qEi9/ajTi/q8jbCpk7SC0Mtf2KtU=";

  # Disable cargo-auditable until https://github.com/rust-secure-code/cargo-auditable/issues/124 is solved.
  auditable = false;

  nativeCheckInputs = [ util-linux ];

  # take too long
  doCheck = false;
  # checkType = "debug";
  checkFlags = [
    "--skip=cost::tests::booked_cost_new_panics_in_debug_on_overflow"
    "--skip=cost::tests::booked_cost_new_rejects_inconsistent_pair_in_debug"
    "--skip=cost::tests::booked_cost_new_rejects_zero_units_in_debug"
    "--skip=cst::bc_lexer_drift::test_bc_lexer_matches_beancount_lex_iter_string"
    "--skip=intern::tests::test_string_table_is_required_both_ways"
    "--skip=intern::tests::test_string_table_rejects_an_index_past_the_table"
  ];

  doInstallCheck = true;
  nativeInstallCheckInputs = [ versionCheckHook ];

  meta = {
    description = "Rust implementation of Beancount";
    homepage = "https://rustledger.github.io/";
    downloadPage = "https://github.com/rustledger/rustledger/releases";
    changelog = "https://github.com/rustledger/rustledger/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.gpl3Only;
    maintainers = with lib.maintainers; [ prince213 ];
    mainProgram = "rledger";
  };
})
