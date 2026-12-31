{
  lib,
  python3Packages,
  gh,
  gitMinimal,
  gittuf,
  zizmor,
}:

let
  inherit (python3Packages) darnit-core;

  testPlugins = [
    "darnit-csl"
    "darnit-hello"
    "darnit-testchecks"
  ];

  buildTestPlugin =
    pname:
    python3Packages.buildPythonPackage {
      inherit pname;
      inherit (darnit-core) src;
      version = "0.1.0";
      pyproject = true;

      sourceRoot = "${darnit-core.src.name}/packages/${pname}";

      build-system = [ python3Packages.hatchling ];

      dependencies = [ darnit-core ];
    };
in
python3Packages.buildPythonApplication {
  pname = "darnit-mcp";
  inherit (darnit-core) version src;
  pyproject = true;

  build-system = [ python3Packages.hatchling ];

  dependencies = with python3Packages; [
    darnit-amber
    darnit-baseline
    darnit-core
    darnit-gittuf
    darnit-reproducibility
  ];

  makeWrapperArgs = [
    "--suffix"
    "PATH"
    ":"
    (lib.makeBinPath [
      gh
      gitMinimal
      gittuf
      zizmor
    ])
  ];

  nativeCheckInputs = [
    gitMinimal
  ]
  ++ map buildTestPlugin testPlugins
  ++ (with python3Packages; [
    jsonschema
    pytest-asyncio
    pytestCheckHook
    syrupy
  ]);

  preCheck = ''
    export HOME=$(mktemp -d)
  ''
  # Test plugins locate their framework TOML relative to the source tree
  + lib.concatMapStrings (pname: ''
    export PYTHONPATH="$PWD/packages/${pname}/src:$PYTHONPATH"
  '') testPlugins;

  disabledTestPaths = [
    # Requires skills-ref, which is not packaged
    "tests/darnit/test_skills_spec.py"
    # Runs linters over the source tree
    "tests/test_lint.py"
    # Invoke the CLI through `uv run`
    "tests/packaging/test_wheel_install_config.py"
    "tests/test_main.py"
    # Starts the darnit script beside the Python interpreter
    "tests/integration/test_mcp_server.py"
  ];

  disabledTests = [
    # Invoke the CLI through `uv run`
    "test_help_lists_harness_subcommand"
    "test_regenerated_output_matches_prefeature_baseline"
    # Downloads the SARIF schema
    "test_sarif_"
    # The mock MCP server subprocess runs with a filtered environment that
    # drops PYTHONPATH, so it cannot import its dependencies
    "test_arg_substitution"
    "test_fail_when_expr_false"
    "test_pass_evaluates_expr_over_result"
    "test_pool_survives_captured_sys_stderr"
    "test_progress_log_line_emitted"
    "test_teardown_on_success_path"
    "test_tool_side_error_produces_error_no_broken"
    "test_tool_timeout_produces_error_marks_broken"
    "test_trusted_publisher_absent_label_is_operator_trusted_path"
    "test_verification_success_trust_label"
    "TestMcpStrictCelExpressions"
    # Runs the Python interpreter without PYTHONPATH
    "test_installed_sigstore_exposes_from_trust_config"
    # The root directory is not owned by root in the sandbox
    "test_config_show_reports_source_digest_and_redacts_env"
    "test_private_file_passes"
    # Links `gh` to `true`, but coreutils is a single binary
    "test_a_successful_answer_of_no_releases_concludes_false"
    # Runs a stand-in tool with a restricted PATH
    "test_stand_in_tools_are_first_on_path"
  ];

  # Updated together with darnit-core
  passthru.updateScript = null;

  pythonImportsCheck = [
    "darnit"
    "darnit_amber"
    "darnit_baseline"
    "darnit_gittuf"
    "darnit_reproducibility"
  ];

  meta = {
    inherit (darnit-core.meta)
      homepage
      changelog
      license
      maintainers
      mainProgram
      ;
    description = "Pluggable compliance audit framework";
  };
}
