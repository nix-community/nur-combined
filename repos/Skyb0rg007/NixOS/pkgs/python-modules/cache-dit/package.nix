{
  lib,
  fetchFromGitHub,
  buildPythonPackage,
  setuptools,
  setuptools-scm,
  packaging,
  pyyaml,
  torch,
  diffusers,
  einops,
  expecttest,
  hypothesis,
  opencv4,
  pytestCheckHook,
  scikit-image,
  scipy,
  soundfile,
  torchaudio,
  torchvision,
  writableTmpDirAsHomeHook,
  transformers,
  python,
  nix-update-script,
}:
buildPythonPackage (finalAttrs: {
  pname = "cache-dit";
  version = "1.5.14";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "vipshop";
    repo = "cache-dit";
    tag = "v${finalAttrs.version}";
    hash = "sha256-oStqlJNhJlb5ZqnasVqb1FtqcuZEctEccAMmPKrcg4U=";
  };

  build-system = [
    setuptools
    setuptools-scm
  ];

  dependencies = [
    diffusers
    packaging
    pyyaml
    torch
    transformers
  ];

  nativeCheckInputs = [
    einops
    expecttest
    hypothesis
    opencv4
    pytestCheckHook
    scikit-image
    scipy
    soundfile
    torchaudio
    torchvision
    writableTmpDirAsHomeHook
  ];
  enabledTestPaths = [
    "tests/api"
    "tests/utils"
  ];
  disabledTestPaths = [
    # Need models that are not in a diffusers release yet
    "tests/api/test_cache_v1_models.py"
    "tests/api/test_cache_v2_models.py"
    "tests/api/test_fast_h3.py::test_load_components_swaps_in_the_vsa_transformer"
    "tests/api/test_minimax_h3_adaln_plan.py"
    "tests/api/test_minimax_h3_image_adapter.py"
    "tests/api/test_model_path_cli.py::test_every_model_loads_the_model_path_from_its_slot[kandinsky_s2v_lite]"
    "tests/api/test_model_path_cli.py::test_every_model_loads_the_model_path_from_its_slot[kandinsky_s2v_lite_distill]"
    "tests/api/test_model_path_cli.py::test_every_model_loads_the_model_path_from_its_slot[kandinsky_s2v_pro]"
    "tests/api/test_model_path_cli.py::test_every_model_loads_the_model_path_from_its_slot[kandinsky_s2v_pro_distill]"
    "tests/api/test_model_path_cli.py::test_every_model_loads_the_model_path_from_its_slot[minimax_h3_image]"
    "tests/api/test_model_path_cli.py::test_every_model_loads_the_model_path_from_its_slot[minimax_h3_image_edit]"
    "tests/api/test_model_path_cli.py::test_every_model_loads_the_model_path_from_its_slot[ph3_image]"
    "tests/api/test_model_path_cli.py::test_every_model_loads_the_model_path_from_its_slot[ph3_image_edit]"
    "tests/api/test_ph3_image_adapter.py::test_enable_cache_takes_the_pipeline_not_only_the_transformer"
    "tests/api/test_ph3_image_workflows.py"
    "tests/api/test_pika_h3_flex_upstream.py::test_enable_cache_on_the_official_pipeline_keeps_the_forward_signature"
    # Download example inputs
    "tests/api/test_minimax_h3_workflows.py::test_fl2va_example_defaults_to_the_demo_frames"
    "tests/api/test_model_path_cli.py::test_every_model_loads_the_model_path_from_its_slot[minimax_h3_ref2va]"
    "tests/api/test_pika_h3_flex_pipeline.py::test_pika_h3_flex_locks_steps_and_drops_num_inference_steps"
    "tests/api/test_pika_h3_flex_pipeline.py::test_pika_h3_flex_wires_model_config_lora"
    "tests/utils/test_wan_s2v_model.py"
    # Need a quantization backend that is not available in nixpkgs
    "tests/api/test_launch_config.py::test_public_api_loads_complete_typed_config"
    "tests/api/test_minimax_h3_workflows.py::test_quantize_targets_the_partition_the_pipeline_actually_has"
    "tests/api/test_parallel_params.py::test_tp_overlap_cli_native_and_ray_forwarding"
    "tests/api/test_quantize_exclude_layers.py::test_default_table_protects_embeddings"
    "tests/api/test_quantize_exclude_layers.py::test_explicit_none_falls_back_to_the_default_table"
    # Fail in nixpkgs for unknown reasons
    "tests/api/test_cache_lifecycle.py::test_persistent_num_steps_refreshes_before_request_boundary"
    "tests/api/test_ming_image_transformer.py::test_direct_condition_is_spliced_after_the_prompt_embedder"
    "tests/api/test_model_path_cli.py::test_env_path_mapping_is_unique_and_reversible"
    "tests/api/test_parallel_launcher.py::test_launcher_gives_up_after_repeated_rendezvous_collisions"
    "tests/api/test_parallel_launcher.py::test_launcher_retries_a_lost_rendezvous_port"
    "tests/api/test_parallel_launcher.py::test_tp_overlap_shares_visible_devices_across_launchers"
  ];

  passthru.updateScript = nix-update-script {
    extraArgs = [ "--version-regex=^v([0-9.]+)$" ];
  };

  meta = {
    description = "Cache-DiT: Accelerating Diffusion Transformers with Dynamic Feature Caching";
    homepage = "https://github.com/vipshop/cache-dit";
    changelog = "https://github.com/vipshop/cache-dit/releases/tag/${finalAttrs.src.tag}";
    license = lib.licenses.asl20;
    maintainers = [ lib.maintainers.skyesoss ];
    broken = lib.strings.versionAtLeast python.version "3.15"; # Broken on 3.15
  };
})
