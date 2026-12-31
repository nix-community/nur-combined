# https://github.com/NixOS/nixpkgs/pull/567590
{
  lib,
  python3Packages,
  source,
  stdenv,
  versionCheckHook,
  writableTmpDirAsHomeHook,
}: let
  disableTestsIfVersion = pkg: version: tests: let
    existing = pkg.disabledTests or [];
    missing = builtins.filter (test: !builtins.elem test existing) tests;
  in
    if lib.getVersion pkg == version && missing != []
    then
      pkg.overridePythonAttrs (old: {
        disabledTests = (old.disabledTests or []) ++ missing;
      })
    else pkg;

  # Pin mcp to v1 within mcp-atlassian's Python scope so fastmcp and other
  # transitive dependencies stay consistent without overriding the shared scope.
  pythonPackages = python3Packages.overrideScope (
    final: prev:
      {
        mcp = final.mcp_1;
        fastmcp = disableTestsIfVersion prev.fastmcp "3.4.7" [
          # https://github.com/NixOS/nixpkgs/issues/607352
          # mcp 1.30 adds an optional issuer field to OAuthClientInformationFull.
          "test_storage_data_structure"
        ];
      }
      // lib.optionalAttrs stdenv.hostPlatform.isDarwin {
        # Work around upstream nixpkgs test failures on Darwin.
        anthropic = disableTestsIfVersion prev.anthropic "2.10.0" [
          # https://github.com/NixOS/nixpkgs/pull/607860 (merged: master)
          # Connecting to a bound non-listening loopback socket times out on Darwin.
          "test_aiohttp_refused_connection_is_not_a_timeout"
        ];
        fakeredis = disableTestsIfVersion prev.fakeredis "2.41.0" [
          # https://github.com/NixOS/nixpkgs/issues/607050
          # https://github.com/NixOS/nixpkgs/pull/607826 (merged: master)
          # Floating-point rounding mismatch with valkey 9.2 on aarch64-darwin.
          "test_increx_byfloat_bounds[Strict"
        ];
      }
  );
in
  pythonPackages.buildPythonApplication {
    pname = "mcp-atlassian";
    version = lib.removePrefix "v" source.version;
    inherit (source) src;
    pyproject = true;

    build-system = with pythonPackages; [
      hatchling
      uv-dynamic-versioning
    ];

    dependencies = with pythonPackages;
      [
        anyio
        atlassian-python-api
        beautifulsoup4
        cachetools
        click
        cryptography
        fakeredis
        fastmcp
        httpx
        keyring
        markdown
        markdown-to-confluence
        markdownify
        mcp
        pydantic
        pymdown-extensions
        python-dateutil
        python-dotenv
        requests
        starlette
        thefuzz
        trio
        truststore
        types-python-dateutil
        unidecode
        urllib3
        uvicorn
      ]
      ++ requests.optional-dependencies.socks;

    pythonRelaxDeps = [
      "fakeredis" # nixpkgs version too new
      "pymdown-extensions" # https://github.com/NixOS/nixpkgs/pull/571450
    ];

    # types-cachetools is obsolete for cachetools >=7.1.
    pythonRemoveDeps = ["types-cachetools"];

    nativeCheckInputs = with pythonPackages; [
      jinja2
      pypac
      pytest-asyncio
      pytestCheckHook
      pyyaml
      versionCheckHook
      writableTmpDirAsHomeHook
    ];

    enabledTestPaths = ["tests/unit"];

    disabledTests = [
      # markdown-to-confluence >= 0.6.7 collapses soft line breaks and continuation
      # indentation into a single space rather than three spaces.
      "test_multiline_list_items_keep_inline_formatting"
      # assert 405 == 421
      "test_operator_credential_mode_refuses_foreign_host_and_origin[asyncio-ALLOW_GLOBAL_CRED_FALLBACK-sse]"
      "test_operator_credential_mode_refuses_foreign_host_and_origin[asyncio-IGNORE_HEADER_AUTH-sse]"
      # assert 405 == 403
      "test_operator_credential_mode_refuses_foreign_origin_on_any_address[asyncio-sse]"
    ];

    disabledTestPaths = [
      # Timing sensitive tests that often fail unless run in isolation.
      "tests/unit/preprocessing/test_conversion_growth.py"
      "tests/unit/preprocessing/test_linear_time.py"
      # Invokes uv to manage a separate development environment.
      "tests/unit/test_stdio_lifecycle.py"
    ];

    pythonImportsCheck = ["mcp_atlassian"];

    meta = {
      description = "MCP server for Atlassian products";
      homepage = "https://github.com/sooperset/mcp-atlassian";
      license = lib.licenses.mit;
      maintainers = with lib.maintainers; [attila];
      mainProgram = "mcp-atlassian";
      sourceProvenance = [lib.sourceTypes.fromSource];
    };
  }
