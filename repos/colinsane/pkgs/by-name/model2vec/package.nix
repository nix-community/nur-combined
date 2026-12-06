{
  fetchFromGitHub,
  gitUpdater,
  lib,
  model2vec_rs,
  python3,
  skeletoken,
  stdenv,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "model2vec";
  version = "0.12.1";

  src = fetchFromGitHub {
    owner = "MinishLab";
    repo = "model2vec";
    tag = "v${finalAttrs.version}";
    hash = "sha256-fhwvbql1EVc8BrdD3ZBXwPHt16/NyNLjfVVxMwdkwpU=";
  };

  nativeBuildInputs = [
    python3.pkgs.pypaBuildHook
    python3.pkgs.pypaInstallHook
    python3.pkgs.setuptools
    python3.pkgs.setuptools-scm
  ];
  propagatedBuildInputs = [
    model2vec_rs
    python3.pkgs.huggingface-hub
    python3.pkgs.jinja2
    python3.pkgs.numpy
    python3.pkgs.safetensors
    python3.pkgs.tokenizers
    python3.pkgs.tqdm
    # optionals:
    # distill = ["torch", "transformers<5.4.0", "skeletoken>=0.6.0,<0.7.0"]
    # onnx = ["onnx", "torch", "onnxruntime", "onnxscript", "skeletoken>=0.6.0,<0.7.0"]
    # train = ["torch", "datasets>=4.0.0"]
    # quantization = ["scikit-learn"]
    # integration = ["mteb"]
    # TODO: enable these optional dependencies; disabled until they're fixed to cross-compile
    # python3.pkgs.datasets
    # python3.pkgs.onnx
    # python3.pkgs.onnxruntime
    # python3.pkgs.onnxscript
    python3.pkgs.scikit-learn
    # python3.pkgs.torch
    python3.pkgs.transformers
    # python3.pkgs.mteb # not packaged for nix
    skeletoken
  ];

  nativeCheckInputs = [
    python3.pkgs.pytestCheckHook
    python3.pkgs.pythonImportsCheckHook
  ];

  # tests = ["scikit-learn", "skops"]
  checkInputs = [
    python3.pkgs.skops
    # conftest itself requires datasets and torch.
    python3.pkgs.datasets
    python3.pkgs.torch
  ];

  doCheck = true;

  disabledTestPaths = [
    # these rely on network access to hf.co
    "tests/integration/test_onnx_export.py::test_onnx_export_matches_encode_on_real_sentences"
    "tests/integration/test_onnx_export.py::test_onnx_export_writes_pad_token_id"
    # these rely on `mteb` (Model Text Encoding Benchmark), not currently packaged for nix.
    "tests/integration/test_distill_regression.py"
    "tests/integration/test_pretrained_model_regression.py"
    # these require onnx
    "tests/integration/test_onnx_export.py"
    "tests/test_export_to_onnx.py"
    # # these require `torch` (TODO: enable)
    # "tests/conftest.py"
    # "tests/test_export_to_onnx.py"
    # "tests/test_trainable.py"
  ];

  pythonImportsCheck = [ "model2vec" ];

  passthru = {
    pythonModule = python3;
    updateScript = gitUpdater {
      rev-prefix = "v";
    };
  };

  meta = {
    platforms = lib.platforms.linux;
    broken = stdenv.hostPlatform.isMusl;
  };
})
