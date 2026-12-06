{
  # keep-sorted start
  buildGoModule,
  fetchFromTangled,
  git,
  go,
  installShellFiles,
  lib,
  makeWrapper,
  openssh,
  python314Packages,
  stdenv,
  # keep-sorted end
}: let
  inherit
    (lib)
    # keep-sorted start
    makeBinPath
    optionalString
    versionOlder
    # keep-sorted end
    ;

  # FastMCP 3.x requires the MCP 1.x SDK.
  pythonPackages = python314Packages.overrideScope (_final: prev: {
    mcp = prev.mcp_1 or prev.mcp;
  });
in
  buildGoModule (finalAttrs: {
    pname = "tg";
    version = "0.10.0-unstable-2026-12-06";

    src = fetchFromTangled {
      did = "did:plc:g5uweck3xar3m745g43giuhr";
      rev = "7e2ad81ca69875533e8e56fa1d0e41aa35fd4fe2";
      hash = "sha256-cVNejFL4OAkEzYms2JhegY3Se/z/hB3HXckjv8/v97M=";
    };

    vendorHash = "sha256-3kFxFMgsyLYpMZjM6NZvmmEh2CEqkOtFQz2eSDOj94g=";
    proxyVendor = true;

    subPackages = ["cmd/tg"];

    nativeBuildInputs = [
      # keep-sorted start
      installShellFiles
      makeWrapper
      # keep-sorted end
    ];

    # Remote detection tests resolve SSH host aliases through ssh -G.
    nativeCheckInputs = [
      # keep-sorted start
      git
      openssh
      # keep-sorted end
    ];

    # The version is a Go constant, which -X ldflags cannot override.
    postPatch = ''
      sed -i -E 's/^([[:space:]]*version = )"[^"]+"$/\1"${finalAttrs.version}"/' internal/cli/root.go
      grep -qF 'version = "${finalAttrs.version}"' internal/cli/root.go
    '';

    ldflags = [
      "-s"
      "-w"
    ];

    # Test every package, not only subPackages.
    checkPhase = ''
      runHook preCheck
      go test ./...
      runHook postCheck
    '';

    postInstall =
      ''
        makeWrapper ${finalAttrs.passthru.tgmcp}/bin/tgmcp $out/bin/tgmcp \
          --set-default TGMCP_EXECUTABLE $out/bin/tg \
          --prefix PATH : ${makeBinPath [git openssh]}
      ''
      + optionalString (stdenv.buildPlatform.canExecute stdenv.hostPlatform) ''
        manPageDir=$(mktemp -d)
        $out/bin/tg man "$manPageDir"
        installManPage "$manPageDir"/*

        installShellCompletion --cmd tg \
          --bash <($out/bin/tg completion bash) \
          --fish <($out/bin/tg completion fish) \
          --zsh <($out/bin/tg completion zsh)
      '';

    passthru.tgmcp = pythonPackages.buildPythonApplication {
      pname = "tgmcp";
      inherit (finalAttrs) version src;
      pyproject = true;

      sourceRoot = "${finalAttrs.src.name}/mcp";

      # Upstream pins uv_build to a minor series; drop whatever bound it sets.
      # Its tests target FastMCP 4's snake_case tool attributes.
      postPatch = ''
        sed -i -E 's/"uv_build[^"]*"/"uv_build"/' pyproject.toml
        ! grep -q 'uv_build[<>=~!]' pyproject.toml

        substituteInPlace tests/test_tools.py \
          --replace-fail '.input_schema' '.inputSchema' \
          --replace-fail '.output_schema' '.outputSchema' \
          --replace-fail '.read_only_hint' '.readOnlyHint' \
          --replace-fail '.idempotent_hint' '.idempotentHint' \
          --replace-fail '.destructive_hint' '.destructiveHint'
      '';

      build-system = [pythonPackages.uv-build];

      dependencies = with pythonPackages; [
        # keep-sorted start
        fastmcp
        pydantic
        # keep-sorted end
      ];

      # ruff and ty are development tools listed as runtime dependencies.
      pythonRemoveDeps = [
        # keep-sorted start
        "ruff"
        "ty"
        # keep-sorted end
      ];
      pythonRelaxDeps = [
        # keep-sorted start
        "fastmcp"
        "pydantic"
        # keep-sorted end
      ];

      nativeCheckInputs = with pythonPackages; [
        # keep-sorted start
        pytest-asyncio
        pytestCheckHook
        # keep-sorted end
      ];

      pythonImportsCheck = ["tgmcp"];
    };

    meta = with lib; {
      # go.mod requires Go 1.27.4; nixos-26.05 ships an older Go.
      broken = versionOlder go.version "1.27.4";

      # keep-sorted start
      description = "Command-line client and MCP server for Tangled";
      homepage = "https://tangled.org/aly.codes/tg";
      license = licenses.gpl3Plus;
      mainProgram = "tg";
      platforms = platforms.unix;
      # keep-sorted end
    };
  })
