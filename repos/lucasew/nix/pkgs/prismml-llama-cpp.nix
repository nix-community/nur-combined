{
  llama-cpp,
  fetchFromGitHub,
  fetchNpmDeps,
  lib,
}:

(llama-cpp.override { cudaSupport = true; }).overrideAttrs (
  final: prev: {
    pname = "prismml-llama-cpp";
    version = "0.9.0-prism-b12997";

    src = fetchFromGitHub {
      owner = "PrismML-Eng";
      repo = "llama.cpp";
      rev = "ba8becbe83fc7026ead9775f9f9696b576f64417";
      hash = "sha256-2UIAgG4Rqf21Fa88CoEFg6PeQOiFdtKf2R1KRaa6cZ0=";
    };

    # Upstream llama-cpp patches target ggml-org v0.6.0 and do not apply here.
    # With GGML_BACKEND_DL test-kv-mean-center must call llama_backend_init()
    # itself; the archs test got that upstream, so no patch for it. The fork's
    # test-dfly-fusion calls ggml_graph_plan, which lives in the dlopened CPU
    # backend, so it also needs the NOT GGML_BACKEND_DL guard.
    # This rev knows the qwen4exp arch but not the qwen4 pre-tokenizer, so Qwen4
    # GGUFs die with "unknown pre-tokenizer type: 'qwen4'". Same mapping as
    # upstream master and the fork's codex/qwen4-upstream branch.
    patches = [
      ./prismml-llama-cpp-kv-mean-center.patch
      ./prismml-llama-cpp-test-dfly-dl.patch
      ./prismml-llama-cpp-qwen4-pretok.patch
    ];

    # Both tests require the download fixture, so excluding test-download-model
    # alone still runs that fixture. No network here.
    disabledTests = prev.disabledTests ++ [
      "test-save-load-state"
      "test-state-restore-fragmented"
    ];

    # tools/ui lockfile follows upstream v0.9.0. Newer nixpkgs llama-cpp
    # moved the UI to ui/apps/chat; our fork still has it under tools/ui.
    npmRoot = "tools/ui";
    npmDepsHash = "sha256-XLtEZsSFdk+2SyfXzBp8HQ2e27PQPpDCn1YjePU1/9w=";
    npmDeps = fetchNpmDeps {
      name = "${final.pname}-${final.version}-npm-deps";
      inherit (final) src patches;
      preBuild = ''
        pushd tools/ui
      '';
      hash = final.npmDepsHash;
    };

    cmakeFlags = (prev.cmakeFlags or [ ]) ++ [
      (lib.cmakeFeature "LLAMA_BUILD_NUMBER" "12997")
      (lib.cmakeFeature "LLAMA_BUILD_COMMIT" "ba8becb")
    ];

    meta = prev.meta // {
      description = "PrismML llama.cpp fork with ternary GGUF kernels";
      homepage = "https://github.com/PrismML-Eng/llama.cpp";
      mainProgram = "llama-server";
    };
  }
)
