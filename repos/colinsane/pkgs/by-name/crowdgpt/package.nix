# CrowdGPT: client for training a language model on volunteered computers.
# <https://github.com/Vxtzq/CrowdGPT>
#
### use like:
# ```sh
#   # TUI:
#   $ crowdgpt --headless --anon
#   # stdout-only, no UI
#   $ crowdgpt --no-tui --headless --anon
# ```
#
## HINTS:
### it may take ~20m before you see activity
# > [INFO] [CODEC] server asks for [...]
# followed by model downloads to ~/.local/share/crowdgpt
#
### set `OMP_NUM_THREADS=64` env var
# else failure at runtime on 512thread CPU:
# > OpenBLAS warning: precompiled NUM_THREADS exceeded, adding auxiliary array for thread metadata.
# > Note that your application may still crash, if it is calling OpenBLAS from multiple threads in parallel
# > To avoid this warning, please rebuild your copy of OpenBLAS with a larger NUM_THREADS setting
# > or set the environment variable OMP_NUM_THREADS to 64 or lower
# > zsh: segmentation fault (core dumped)   --headless --anon --no-tui
#
# TODO:
# - [ ] ship the other .py files (crowd_*.py, etc).
#       without these, i can only train the base model, not the MTP model, etc.
{
  fetchFromGitHub,
  lib,
  python3,
  stdenv,
  unstableGitUpdater,
  versionCheckHook,
}:
stdenv.mkDerivation {
  pname = "crowdgpt";
  version = "0-unstable-2026-12-18";

  src = fetchFromGitHub {
    owner = "Vxtzq";
    repo = "CrowdGPT";
    rev = "5e30218defc5fa69fb7d4484eb0158bd740b7ea8";
    hash = "sha256-Se6IWFl3qql4DZpoX9FOT1XO1AcMn0QuWghFVFb7CEA=";
  };

  nativeBuildInputs = [
    python3.pkgs.pypaBuildHook
    python3.pkgs.pypaInstallHook
    python3.pkgs.setuptools
    python3.pkgs.wrapPython
  ];

  propagatedBuildInputs = with python3.pkgs; [
    fastapi
    huggingface-hub
    numpy
    opentelemetry-api
    psutil
    pywebview
    requests
    rich
    safetensors
    sentencepiece
    tiktoken
    torch
    transformers
    uvicorn
  ];

  nativeCheckInputs = [
    # python3.pkgs.pythonImportsCheckHook
    versionCheckHook
  ];

  # pythonImportsCheck = [
  #   "crowdgpt"
  # ];

  # upstream keeps its state (checkpoints, weights, logs) in `checkpoints/` next to `client.py`;
  # patch to use xdg-based dirs instead:
  postPatch = ''
    substituteInPlace client.py \
      --replace-fail \
        'CHECKPOINT_DIR = Path(__file__).resolve().parent / "checkpoints"' \
        'CHECKPOINT_DIR = Path(os.environ["XDG_DATA_HOME"]) / "crowdgpt/checkpoints" if "XDG_DATA_HOME" in os.environ else Path(os.environ.get("HOME", "~")) / ".local/share/crowdgpt/checkpoints"'
    mv client.py crowdgpt

    cat > setup.py <<EOF
    from setuptools import setup
    setup(name='crowdgpt', scripts=["crowdgpt"], py_modules=[])
    EOF
  '';

  makeWrapperArgs = [
    "--set-default"
    "CROWDGPT_NO_UPDATE"
    "1"
    "--set-default"
    "CROWDGPT_UPDATE_POLICY"
    "off"
  ];

  postFixup = ''
    wrapPythonPrograms
  '';

  preInstallCheck = ''
    export XDG_DATA_HOME=$(mktemp -d)
    mkdir -p $XDG_DATA_HOME/crowdgpt
    versionCheckKeepEnvironment=(XDG_DATA_HOME)
    version=crowdgpt-client
  '';

  doCheck = true;
  doInstallCheck = true;
  strictDeps = true;

  passthru = {
    pythonModule = python3;
    updateScript = unstableGitUpdater { };
  };

  meta = {
    description = "Client for training a language model on volunteered computers";
    homepage = "https://crowdgpt.net";
    license = lib.licenses.gpl3Only;
    maintainers = with lib.maintainers; [ colinsane ];
    mainProgram = "crowdgpt";
  };
}
