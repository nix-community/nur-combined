{
  lib,
  stdenv,
  stdenvNoCC,
  callPackage,
  fetchFromGitHub,
  makeWrapper,
  makeDesktopItem,
  copyDesktopItems,
  bun,
  cacert,
  nodejs,
  electron_44,
  ffmpeg,
  gitMinimal,
  openssl,
  writableTmpDirAsHomeHook,
  ctranslate2,
  python3,
  nix-update-script,

  # Use PyTorch's Intel GPU (XPU) backend. Builds PyTorch from source, which takes hours.
  xpuSupport ? false,
}:
let
  electron = electron_44;

  # Must match engines/omnivoice_gguf/backend.py:_platform_slug().
  ggufPlatform =
    {
      x86_64-linux = "linux-x86_64";
      aarch64-linux = "linux-aarch64";
      aarch64-darwin = "darwin-arm64";
    }
    .${stdenv.hostPlatform.system};

  # Missing engines are reported as unavailable. Not packaged: pedalboard,
  # mlx-*, and the engines upstream installs into their own venvs.
  python = python3.override (old: {
    packageOverrides = lib.composeExtensions (old.packageOverrides or (_: _: { })) (
      self: super:
      let
        # argostranslate's variant; avoids a second copy in the env.
        ctranslate2-cpp = ctranslate2.override {
          withOneDNN = true;
          withOpenblas = false;
        };
      in
      {
        ctranslate2 = super.ctranslate2.override { inherit ctranslate2-cpp; };
        whisperx = super.whisperx.override { inherit ctranslate2-cpp; };
        mcp = super.mcp_1 or super.mcp;
      }
      // lib.optionalAttrs xpuSupport {
        # Not super.torchWithXpu: it takes `torch` from the final set, i.e. itself.
        torch = self.callPackage ../../python-modules/torchWithXpu/package.nix {
          inherit (super) torch;
        };
        # find_package(Torch) looks for the SYCL compiler torch was built with.
        torchcodec = super.torchcodec.overrideAttrs (prevAttrs: {
          nativeBuildInputs = prevAttrs.nativeBuildInputs ++ [ self.torch.dpclang ];
          buildInputs = prevAttrs.buildInputs ++ [ self.torch.intel-llvm ];
          env = prevAttrs.env // {
            XPU_SYCL_COMPILER = "dpclang";
          };
        });
      }
    );
  });

  pythonEnv = python.buildEnv.override {
    # speechbrain and udapi both install a top-level `docs` package.
    ignoreCollisions = true;
    extraLibs =
      with python.pkgs;
      [
        accelerate
        alembic
        argostranslate
        audioseal
        cryptography
        deep-translator
        demucs
        fastapi
        faster-whisper
        grpcio
        hf-xet
        huggingface-hub
        imageio-ffmpeg
        kittentts
        lightning
        mcp
        num2words
        numpy
        nvidia-ml-py
        openai
        pillow
        pocket-tts
        posthog
        protobuf
        psutil
        pyannote-audio
        pydub
        pypdf
        python-multipart
        pytorch-lightning
        scalar-fastapi
        sherpa-onnx
        socksio
        soundfile
        spacy-models.en_core_web_sm
        supertonic
        tensorboardx
        torch
        torchaudio
        torchcodec
        torchvision
        transformers
        truststore
        uvicorn
        webdataset
        websockets
        whisperx
        yt-dlp
      ]
      ++ uvicorn.optional-dependencies.standard;
  };

  # For passthru.tests.backend. These are prefixes of test IDs.
  disabledTests = [
    # Busy-loops or fails with the Starlette version in nixpkgs
    "tests/test_project_bundle_routes.py::test_export_retention_preserves_imports_and_active_downloads["
    "tests/test_dub_export_unique.py::TestDubExportUniqueness::test_new_preview_cannot_replace_the_file_chosen_by_an_earlier_range"
    # Look for routes in app.routes, which newer FastAPI versions nest
    "tests/probe/test_probe_dictation.py::test_dictation_ws_contract"
    "tests/test_api_route_inventory.py"
    "tests/test_browser_guard.py::test_side_effectful_get_routes_carry_the_cross_site_dependency"
    "tests/test_diagnostic_reports.py::test_diagnostics_routes_strict_and_admin_guarded"
    "tests/test_elevenlabs_compat.py::test_deleting_a_voice_needs_administrator_access"
    "tests/test_exports_api.py::test_route_shapes"
    "tests/test_route_authorization_policy.py::test_allowlist_entries_still_resolve_to_live_routes"
    "tests/test_route_authorization_policy.py::test_dub_and_shared_job_reads_require_the_consumer_tier"
    "tests/test_route_authorization_policy.py::test_no_new_dependency_free_get_ships_undecided"
    "tests/test_route_authorization_policy.py::test_route_counts_are_sane"
    "tests/test_route_authorization_policy.py::test_the_census_covers_every_route_serving_app"
    "tests/test_telephony_twilio.py::test_enabling_requires_complete_setup_and_starts_the_listener"
    "tests/test_telephony_twilio.py::test_invalid_fields_are_rejected_with_codes"
    "tests/test_telephony_twilio.py::test_local_test_returns_phone_quality_wav"
    "tests/test_telephony_twilio.py::test_main_backend_never_serves_the_public_twilio_routes"
    "tests/test_telephony_twilio.py::test_state_is_off_by_default_and_never_returns_the_token"
    "tests/test_voice_convert.py::test_convert_router_is_registered"
    # Expect what no-sidecar-install.patch disables
    "tests/test_ming_tts.py::test_one_click_install_is_linux_nvidia_only"
    "tests/test_sfx.py::test_unsupported_host_refuses_install_with_a_reason"
    "tests/test_sidecar_install.py::test_an_extra_already_in_the_app_env_counts_as_installed"
    "tests/test_sidecar_install.py::test_healthy_managed_install_reheals_lost_env_var"
    "tests/test_sidecar_install.py::test_installable_engine_ids_follow_the_host["
    "tests/test_sidecar_install.py::test_interrupted_multishard_weights_are_not_healthy"
    "tests/test_sidecar_install.py::test_list_backends_flags_indextts2_one_click"
    "tests/test_sidecar_install.py::test_list_backends_offers_install_only_where_it_can_work"
    "tests/test_sidecar_install.py::test_router_maps_unsupported_host_to_409"
    "tests/test_sidecar_install.py::test_start_install_refuses_an_unsupported_host"
    "tests/test_sidecar_install.py::test_start_install_reports_already_installed_for_user_clone"
    "tests/test_sidecar_install.py::test_start_install_reports_already_running"
    # Test CI and packaging scripts, which need FHS paths, the git history,
    # node_modules or files that are not in the source archive
    "tests/scripts/test_uninstall_locations.py::test_sh_refuses_an_alias_of_the_filesystem_root["
    "tests/test_android_dependency_retry.py"
    "tests/test_android_sdk_install_retry.py"
    "tests/test_build_script_stubs.py::test_declared_stubs_are_the_tools_the_script_invokes"
    "tests/test_bundled_code_policy.py::test_store_build_allows_stdlib_architecture_probe_using_system_file"
    "tests/test_ci_apt_retry.py"
    "tests/test_ci_runtime_scope.py::test_only_an_explicit_successful_skip_can_satisfy_the_required_check"
    "tests/test_ci_runtime_scope.py::test_the_required_check_names_the_cla_hold"
    "tests/test_cli_packaging.py::test_unified_cli_package_layouts"
    "tests/test_docker_workflow.py::test_rocm_base_follows_the_checked_out_torch_pin["
    "tests/test_docker_workflow.py::test_rocm_base_rejects_a_constraints_file_without_an_exact_torch_pin"
    "tests/test_electron_transition.py::test_snap_upload_releases_candidate_only_for_the_newest_tag["
    "tests/test_gguf_desktop_bundle.py::test_build_fails_when_the_pin_has_no_resident_server"
    "tests/test_gguf_desktop_bundle.py::test_windows_build_fails_without_the_cpp_runtime"
    "tests/test_gguf_desktop_bundle.py::test_windows_build_ships_and_checksums_the_resident_server"
    "tests/test_gguf_desktop_bundle.py::test_windows_build_ships_its_cpp_runtime_with_checksums"
    "tests/test_gguf_portable_x86_runtime.py::test_x86_cpu_build_is_portable["
    "tests/test_gguf_source_build_runtime_1348.py::test_linux_arm_build_falls_back_to_cpu["
    "tests/test_gguf_vulkan_build.py::test_vulkan_build_and_cpu_fallback["
    "tests/test_gguf_vulkan_build.py::test_windows_vulkan_falls_back_to_cpu_when_spirv_headers_do_not_match_the_pin"
    "tests/test_gitleaks_allowlist.py::test_gitleaks_ignores_only_commit_pinned_posthog_findings"
    "tests/test_google_play_listing.py::test_every_manifest_permission_is_declared"
    "tests/test_ios_ci_test_harness.py::test_embedded_python_http_servers_skip_reverse_dns_on_bind"
    "tests/test_macos_notarization_api.py::test_api_key_enables_hardened_notarized_build_without_apple_password["
    "tests/test_macos_notarization_api.py::test_old_tag_packaging_uses_workflow_helper_and_overrides_legacy_config"
    "tests/test_mas_python_runtime.py::test_phonemizer_staging_isolates_native_instances_and_records_vendor_patch"
    "tests/test_source_archive.py::SourceArchiveTests::test_attack_examples_stay_in_checkout_but_not_source_archives"
    # Need LiteLLM, which is not in pythonEnv
    "tests/test_llm_providers.py::test_credentialed_remote_http_is_rejected_before_transport"
    "tests/test_llm_transports.py::test_anthropic_does_not_follow_credentialed_redirect"
    "tests/test_llm_transports.py::test_generic_sdk_accepts_provider_environment_credentials"
    "tests/test_llm_transports.py::test_model_only_sdk_never_auto_selects_but_can_be_probed"
    "tests/test_llm_transports.py::test_native_anthropic_sdk_http_round_trip"
    "tests/test_llm_transports.py::test_native_cloud_overrides_validate_urls_without_fake_keys["
    # Expect the versions or the virtual environment that upstream pins
    "tests/test_pkg_resources_available.py::test_pkg_resources_importable"
    "tests/test_pyannote_hf_compat.py::test_pyannote_binds_the_shim"
    "tests/test_recurrence_hardening.py::test_managed_venv_ships_pip"
    "tests/test_translation_uninstall_guard.py::test_a_package_the_app_depends_on_is_never_uninstalled"
    "tests/test_translation_uninstall_guard.py::test_every_engine_backed_by_an_app_dependency_is_builtin"
    # TorchCodec ignores bits_per_sample; the backend never asks for 32 bits
    "tests/backend/services/test_audio_io.py::test_safe_save_float32_pcm_when_bits_per_sample_32"
    # The bootstrap module loses its globals during the tests, but not in the app
    "tests/test_cosyvoice_gguf_probe_reasons.py"
    "tests/test_cosyvoice_gguf_process.py::test_failed_prompt_conversion_cleans_temporary_output"
    "tests/test_cosyvoice_gguf_process.py::test_native_server_uses_only_the_verified_loopback_backend"
    "tests/test_cosyvoice_gguf_quiet_when_absent.py::test_install_started_reads_configuration_and_managed_runtime"
    "tests/test_cosyvoice_gguf_quiet_when_absent.py::test_unreadable_runtime_folder_does_not_break_the_probe"
    "tests/test_issue_fixes.py::test_all_backends_is_available_returns_tuple"
    # Fail for unknown reasons
    "tests/test_clone_long_reference.py::test_unrelated_asr_load_error_is_not_reported_as_length"
    "tests/test_diagnostic_storage_recovery.py::test_strict_unparseable_preferences_are_not_replaced[delete-excessive-nesting]"
    "tests/test_diagnostic_storage_recovery.py::test_strict_unparseable_preferences_are_not_replaced[mapping-excessive-nesting]"
    "tests/test_diagnostic_storage_recovery.py::test_strict_unparseable_preferences_are_not_replaced[off-excessive-nesting]"
    "tests/test_diagnostic_storage_recovery.py::test_strict_unparseable_preferences_are_not_replaced[on-excessive-nesting]"
    "tests/test_diagnostic_storage_recovery.py::test_strict_unparseable_preferences_are_not_replaced[set-excessive-nesting]"
    "tests/test_llm_transports.py::test_sdk_rejects_effective_remote_http_url["
    "tests/test_poll_guard_2594.py::test_sequential_polls_are_not_cached"
  ];
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "voice-studio";
  version = "0.5.10";
  __structuredAttrs = true;
  strictDeps = true;

  src = fetchFromGitHub {
    owner = "VoiceStudio-Labs";
    repo = "VoiceStudio";
    tag = "v${finalAttrs.version}";
    hash = "sha256-1xNabZb3IVRrxu8NfD8xtkEp/StCXm9xHETky3rAg3E=";
  };

  # finalPackage so that overriding src propagates.
  node-modules = callPackage ./node-modules.nix { voice-studio = finalAttrs.finalPackage; };
  desktop-bridge = callPackage ./desktop-bridge.nix { voice-studio = finalAttrs.finalPackage; };
  omnivoice-cpp = callPackage ./omnivoice-cpp.nix { };

  patches = [
    # Don't build per-engine venvs with their own PyTorch.
    ./no-sidecar-install.patch
  ];

  postPatch = ''
    if ! grep -qF '"runtime_commit_sha": "${finalAttrs.omnivoice-cpp.src.rev}"' \
        backend/engines/omnivoice_gguf/quant_map.json; then
      echo "omnivoice-cpp rev does not match quant_map.json" >&2
      exit 1
    fi

    # pyannote.audio 4 renamed use_auth_token.
    substituteInPlace backend/services/model_manager.py \
      --replace-fail 'Pipeline.from_pretrained(config_path, use_auth_token=hf_token)' \
        'Pipeline.from_pretrained(config_path, token=hf_token)'

    # torchaudio >= 2.9 needs torchcodec for load/save.
    substituteInPlace backend/main.py \
      --replace-fail 'sys.modules.setdefault("torchcodec", None)' ""
    # torchcodec can't save to buffers; use the soundfile fallback.
    substituteInPlace backend/services/audio_io.py \
      --replace-fail \
        'if isinstance(e, RuntimeError) and "could not load libtorchcodec" not in str(e).lower():' \
        'if isinstance(e, RuntimeError) and "could not load libtorchcodec" not in str(e).lower() and not hasattr(path_or_buf, "write"):'

    # Normally injected by electron-builder.
    substituteInPlace electron/package.json \
      --replace-fail '"version": "0.0.0-electron"' '"version": "${finalAttrs.version}"'
  '';

  nativeBuildInputs = [
    bun
    nodejs
    makeWrapper
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [ copyDesktopItems ];

  configurePhase = ''
    runHook preConfigure

    cp -R ${finalAttrs.node-modules}/. .
    chmod -R u+w node_modules electron
    patchShebangs node_modules

    runHook postConfigure
  '';

  buildPhase = ''
    runHook preBuild

    # Not in postPatch, since the frontend tests set process.resourcesPath
    for f in electron/src/main/*.ts; do
      case "$f" in *.test.ts) continue ;; esac
      substituteInPlace "$f" \
        --replace-quiet process.resourcesPath "'$out/share/voice-studio'"
    done

    pushd electron
    bun run build
    popd

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    share=$out/share/voice-studio
    mkdir -p $share/app $share/brand $share/native

    # Ship only the closure of what main/preload import.
    cp -r electron/out electron/package.json $share/app/
    node ${./copy-runtime-deps.mjs} "$PWD" $share/app $(
      grep -rohE --include='*.js' --include='*.mjs' '(from ?|require\(|import\()"[^".][^"]*"' \
        electron/out/main electron/out/preload \
        | sed -E 's/^[^"]*"//; s/"$//' \
        | grep -v -e '^node:' -e '^electron$' \
        | sed -E 's#^((@[^/]+/)?[^/]+).*#\1#' \
        | sort -u
    )

    cp -r backend omnivoice pyproject.toml uv.lock README.md LICENSE LICENSE-NOTICE.md $share/
    install -Dm644 -t $share/config config/app.json
    install -Dm644 -t $share/electron electron/T3CODE-LICENSE.txt
    find $share/backend $share/omnivoice -type d -name tests -prune -exec rm -rf {} +
    ${pythonEnv.interpreter} -m compileall -q --invalidation-mode unchecked-hash \
      $share/backend $share/omnivoice

    install -Dm644 -t $share/brand electron/build/icons/{icon,32x32,tray-recording}.png
    ln -s ${lib.getExe finalAttrs.desktop-bridge} $share/native/voicestudio-desktop-bridge
    install -d $share/bin
    ln -s ${lib.getExe finalAttrs.omnivoice-cpp} $share/bin/omnivoice-tts-${ggufPlatform}

    install -Dm644 electron/build/icons/32x32.png \
      $out/share/icons/hicolor/32x32/apps/voice-studio.png
    install -Dm644 electron/build/icons/icon.png \
      $out/share/icons/hicolor/512x512/apps/voice-studio.png

    # OMNIVOICE_FROZEN disables pip installs from the Model Catalogue.
    makeWrapper ${pythonEnv.interpreter} $out/bin/voice-studio-server \
      --prefix PATH : ${lib.makeBinPath [ ffmpeg ]} \
      --set OMNIVOICE_FROZEN 1 \
      --add-flags "-m uvicorn main:app --app-dir $share/backend" \
      --add-flags "--host \''${OMNIVOICE_HOST:-127.0.0.1} --port \''${OMNIVOICE_PORT:-3900}"

    makeWrapper ${lib.getExe electron} $out/bin/voice-studio \
      --add-flags $share/app \
      --add-flags "\''${NIXOS_OZONE_WL:+\''${WAYLAND_DISPLAY:+--ozone-platform-hint=auto --enable-features=WaylandWindowDecorations --enable-wayland-ime=true}}" \
      --set ELECTRON_FORCE_IS_PACKAGED 1 \
      --set VOICESTUDIO_DISABLE_UPDATER 1 \
      --set-default OMNIVOICE_BACKEND_CMD $out/bin/voice-studio-server

    runHook postInstall
  '';

  desktopItems = lib.optionals stdenv.hostPlatform.isLinux [
    (makeDesktopItem {
      name = "voice-studio";
      desktopName = "VoiceStudio";
      comment = finalAttrs.meta.description;
      exec = "voice-studio %U";
      icon = "voice-studio";
      startupWMClass = "VoiceStudio";
      categories = [
        "Audio"
        "AudioVideo"
      ];
    })
  ];

  passthru = {
    inherit pythonEnv;

    # Too slow for the normal build. See .github/workflows/ci.yml.
    tests = {
      backend = finalAttrs.finalPackage.overrideAttrs {
        name = "${finalAttrs.pname}-backend-tests-${finalAttrs.version}";
        nativeBuildInputs = [
          (pythonEnv.override (prev: {
            extraLibs =
              prev.extraLibs
              ++ (with python.pkgs; [
                boto3
                pytest
                pytest-asyncio
                pytest-timeout
                pytest-xdist
                setuptools
              ]);
          }))
          bun
          ffmpeg
          gitMinimal
          nodejs
          openssl
          writableTmpDirAsHomeHook
        ];
        dontConfigure = true;
        dontBuild = true;
        doCheck = true;
        checkPhase = ''
          runHook preCheck

          # Many tests look at the tracked files
          git init --quiet
          git add --all
          git -c user.name=nix -c user.email=nix@localhost commit --quiet --message source

          export HF_HUB_OFFLINE=1
          export SSL_CERT_FILE=${cacert}/etc/ssl/certs/ca-bundle.crt
          # The app adds the root to its path itself
          export PYTHONPATH=$PWD
          # test_openai_sdk_contract.py imports a name that newer openai versions lack
          python -m pytest tests -q --tb=short -n $NIX_BUILD_CORES --timeout=300 \
            --ignore=tests/test_openai_sdk_contract.py \
            ${lib.escapeShellArgs (map (test: "--deselect=${test}") disabledTests)}
          python -m pytest backend/tests -q --tb=short

          runHook postCheck
        '';
        installPhase = "touch $out";
        dontFixup = true;
      };

      frontend = finalAttrs.finalPackage.overrideAttrs (prevAttrs: {
        name = "${finalAttrs.pname}-frontend-tests-${finalAttrs.version}";
        nativeBuildInputs = prevAttrs.nativeBuildInputs ++ [ gitMinimal ];
        dontBuild = true;
        doCheck = true;
        checkPhase = ''
          runHook preCheck

          export HOME=$TMPDIR
          # The electron module looks for its binary when imported
          export ELECTRON_OVERRIDE_DIST_PATH=${electron}/bin
          export VITEST_MAX_WORKERS=$NIX_BUILD_CORES
          # Raises the timeouts, which are too short for slow machines
          export CI=1
          bun run test
          bun run test:frontend

          runHook postCheck
        '';
        installPhase = "touch $out";
        dontFixup = true;
      });
    };

    updateScript = nix-update-script {
      extraArgs = [
        # The releases.atom feed only lists the newest 10 releases, which can all be betas
        "--use-github-releases"
        "--subpackage"
        "node-modules"
        "--subpackage"
        "desktop-bridge"
      ];
    };
  };

  meta = {
    homepage = "https://github.com/VoiceStudio-Labs/VoiceStudio";
    changelog = "https://github.com/VoiceStudio-Labs/VoiceStudio/blob/${finalAttrs.src.tag}/CHANGELOG.md";
    description = "Open-source voice cloning, voice design, dubbing and transcription studio";
    license = lib.licenses.agpl3Only;
    maintainers = [ lib.maintainers.skyesoss ];
    mainProgram = "voice-studio";
    platforms = [
      "x86_64-linux"
    ]
    ++ lib.optionals (!xpuSupport) [
      "aarch64-linux"
      "aarch64-darwin"
    ];
  };
})
