{
  lib,
  buildGoLatestModule,
  coreutils,
  git,
  lsof,
  openssh,
  procps,
  source,
  stdenv,
  tmux,
  versionCheckHook,
  writeShellScriptBin,
}:
buildGoLatestModule {
  pname = "agent-deck";
  version = lib.removePrefix "v" source.version;
  inherit (source) src;

  patches = [./tests.patch];
  vendorHash = "sha256-L+RZ9yCC8Bmhk82jErhaaa7gp4ZQNymfadEOn03hU7g=";
  subPackages = ["cmd/agent-deck"];
  doCheck = true;
  doInstallCheck = true;

  # The upstream suite marks subprocess and external-service tests as short.
  checkFlags = [
    "-short"
    "-skip"
    "^(${lib.concatStringsSep "|" ([
        "TestBuild1000SessionsWithTraceDBWithinBudget"
        "TestBuild1000SessionsWithinBudget"
        # Throughput varies with sandbox load and host performance.
        "TestDefaultOutputTapThroughput"
        "TestDivert_ConcurrentWritersAndChildren"
        "TestEngineFailingFollowKeepsPolling"
        "TestEngineMirrorStopsOnTransport"
        "TestInstallTickCancellationPreservesNonce"
        "TestOutputBatchThroughput"
      ]
      ++ lib.optionals stdenv.hostPlatform.isDarwin [
        "TestEngineRetriesFollowLater"
        "TestPiWakeSocket_WriteFailureAfterDialIsCommittedNeverUnavailable"
        "TestSpoolAppendMedianUnderOneMillisecond"
        # Mocks docker exec on the host, where /proc/self does not exist on Darwin.
        "TestVerifyHomeSeeds_ClosedHomeFolder"
      ])})$"
  ];
  checkPhase = ''
    runHook preCheck
    export GOFLAGS=''${GOFLAGS//-trimpath/}
    # The fake vault inherits the production vault's deliberately restricted PATH.
    substituteInPlace internal/ask/helpers_test.go \
      --replace-fail 'env >>' '${lib.getExe' coreutils "env"} >>' \
      --replace-fail "| tr '/' '_'" "| ${lib.getExe' coreutils "tr"} '/' '_'" \
      --replace-fail 'then cat >&2' 'then ${lib.getExe' coreutils "cat"} >&2' \
      --replace-fail 'cat > "$store/$n"' '${lib.getExe' coreutils "cat"} > "$store/$n"'
    # Avoid FHS shell paths in test scripts.
    patchShebangs internal/provider/testdata examples/providers/docker/sandbox-setup.sh
    ${lib.optionalString stdenv.hostPlatform.isDarwin ''
      # Darwin's regcomp(3) rejects repetitions above RE_DUP_MAX = 255.
      substituteInPlace examples/providers/docker/sandbox-setup.sh \
        --replace-fail '{20,4096}' '{20,255}'
    ''}
    # Recall readers canonicalise discovered paths, unlike the tests' temporary paths.
    export TMPDIR=${
      if stdenv.hostPlatform.isDarwin
      then "/private/tmp"
      else "/tmp"
    }
    export HOME="$(mktemp -d)"
    export XDG_CACHE_HOME="$HOME/.cache"
    export XDG_CONFIG_HOME="$HOME/.config"
    export XDG_DATA_HOME="$HOME/.local/share"
    export XDG_STATE_HOME="$HOME/.local/state"
    mkdir -p "$XDG_CACHE_HOME" "$XDG_CONFIG_HOME" "$XDG_DATA_HOME" "$XDG_STATE_HOME"

    # These packages need FHS paths, downloads, live services, or timing-sensitive streams.
    go test $checkFlags $(go list ./... | grep -Ev '/(${lib.concatStringsSep "|" [
      "cmd/agent-deck"
      "conductor"
      "internal/core/daemon"
      "internal/git"
      "internal/session"
      "internal/tmux"
      "internal/tuitest"
      "internal/ui"
      "internal/web"
      "scripts"
      "tools/funccheck"
      "tools/visualcheck"
    ]})$')
    runHook postCheck
  '';
  nativeCheckInputs =
    [git lsof openssh procps tmux]
    ++ lib.optionals stdenv.hostPlatform.isDarwin [
      # The sandbox cannot reach a user GUI launchd domain.
      (writeShellScriptBin "launchctl" "")
    ];

  nativeInstallCheckInputs = [versionCheckHook];
  versionCheckProgram = "${placeholder "out"}/bin/agent-deck";

  meta = {
    description = "Terminal session manager for AI coding agents";
    homepage = "https://github.com/asheshgoplani/agent-deck";
    license = lib.licenses.mit;
    mainProgram = "agent-deck";
    maintainers = with lib.maintainers; [attila];
    sourceProvenance = [lib.sourceTypes.fromSource];
  };
}
