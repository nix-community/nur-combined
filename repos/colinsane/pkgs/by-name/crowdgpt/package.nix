# CrowdGPT: client for training a language model on volunteered computers.
# <https://github.com/Vxtzq/CrowdGPT>
#
### use like:
# ```sh
#   # TUI:
#   $ crowdgpt --headless --anon
#   # stdout-only, no UI
#   $ crowdgpt --no-tui --headless --anon --no-tokenizer
# ```
#
## HINTS:
### it may take ~20m before you see activity
# > [INFO] [CODEC] server asks for [...]
# followed by model downloads to ~/.local/share/crowdgpt
### ~/.cache/huggingface contents:
# - only contains data used by the UI (e.g. to *use* the model, not to *train* it).
# - disable that via `--no-tokenizer` flag.
#   ondocumented flag. it forces `tokenizer.PREVIEW_ENABLED = false`;
#   the "preview" i think is that every 10s it performs inference against the model to show what it would render.
# - or move it elsewhere via `HF_HOME=~/.local/share/crowdgpt/huggingface`
{
  fetchFromGitHub,
  gitUpdater,
  lib,
  python3,
  stdenv,
  versionCheckHook,
  writableTmpDirAsHomeHook,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "crowdgpt";
  version = "4.51";

  src = fetchFromGitHub {
    owner = "Vxtzq";
    repo = "CrowdGPT";
    rev = "v${finalAttrs.version}";
    hash = "sha256-dWZcHfoVhaU5EE5kyXES/s3Ws16aaj/z2MPpYRRd898=";
  };

  nativeBuildInputs = [
    python3.pkgs.pypaBuildHook
    python3.pkgs.pypaInstallHook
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
    python3.pkgs.pythonImportsCheckHook
    versionCheckHook
    writableTmpDirAsHomeHook
  ];

  # `crowdgpt` imports sibling modules (crowd_sparse, crowd_mtp, crowd_dash, ...) lazily.
  # these are *all* strictly optional.
  # - (crowd_dash): required by the web UI.
  # - ~crowd_diloco~: dead code; previously a CROWDGPT_PARADIGM option?
  # - (crowd_dust): optional paradigm
  # - ~crowd_jepa~: dead code
  # - (crowd_mosaic): optional paradigm
  # - crowd_mtp: imported by client.py to train not just the model weights, but also the MTP portion.
  # - (crowdgpt_ng): used by crowd_diloco.py
  # - crowd_paradigm: abstraction over the optional "experiments"
  #   - backprop", "solo", "relora", "dust", "mosaic"
  # - (crowd_relora): optional paradigm
  # - (crowd_solo): optional paradigm
  # - **crowd_sparse**: cuts model weight uploads from ~1GB to ~125MB, after each round (only uploads the modified weights).
  #   this one is heavily recommended; codebase alludes to it being required, even though it's not *technically* (yet?)
  # - (crowd_web): optional web frontend, loaded by client.py
  # - ~hivemind_*~: never used; dead/legacy code
  # - (mx250_*): optimized routines specifically for NVIDIA MX250 card (never loaded elsewhere).
  pythonImportsCheck = [
    "crowdgpt"
  ];

  # upstream keeps its state (checkpoints, weights, logs) in `checkpoints/` next to `client.py`;
  # patch to use xdg-based dirs instead:
  postPatch = ''
    substituteInPlace crowdgpt/client/core/storage.py \
      --replace-fail \
        'CHECKPOINT_DIR = launcher.CLIENT_FILE.resolve().parent / "checkpoints"' \
        'CHECKPOINT_DIR = Path(os.environ["XDG_DATA_HOME"]) / "crowdgpt/checkpoints" if "XDG_DATA_HOME" in os.environ else Path(os.environ.get("HOME", "~")) / ".local/share/crowdgpt/checkpoints"'
  '';

  postFixup = ''
    rm $out/bin/crowdgpt-offline-round  # not useful
    wrapPythonPrograms
    # convenience for how i'd generally like to run it.
    # see also: <repo:Vxtzq/CrowdGPT:scripts/offline_round.py>
    makeWrapper $out/bin/crowdgpt $out/bin/crowdgpt-headless \
      --add-flags "--no-tui --headless --anon --no-tokenizer --no-update"
  '';

  makeWrapperArgs = [
    "--set-default"
    "CROWDGPT_NO_UPDATE"
    "1"
    "--set-default"
    "CROWDGPT_UPDATE_POLICY"
    "off"
    # avoid a runtime crash on a 512thread CPU:
    # > OpenBLAS warning: precompiled NUM_THREADS exceeded, adding auxiliary array for thread metadata.
    # > Note that your application may still crash, if it is calling OpenBLAS from multiple threads in parallel
    # > To avoid this warning, please rebuild your copy of OpenBLAS with a larger NUM_THREADS setting
    # > or set the environment variable OMP_NUM_THREADS to 64 or lower
    # > zsh: segmentation fault (core dumped)   --headless --anon --no-tui
    # nixpkgs builds openblas with NUM_THREADS=64 since 2015.
    # <https://github.com/nixos/nixpkgs/commit/c90744fcb502263497a7e07548a2f0a7e574d7a8>
    # <repo:nixos/nixpkgs:pkgs/development/libraries/science/math/openblas/default.nix>
    # <https://github.com/NixOS/nixpkgs/pull/8182>
    # unclear why that value was chosen, nor what effect compiling openblas with a larger value here would really have.
    # - does it bloat memory usage?
    # - would it negatively affect workloads, by making the synchronization more expensive?
    "--set-default"
    "OMP_NUM_THREADS"
    "64"
  ];

  versionCheckKeepEnvironment = [ "HOME" ];

  doCheck = true;
  doInstallCheck = true;
  strictDeps = true;

  passthru = {
    pythonModule = python3;
    updateScript = gitUpdater {
      rev-prefix = "v";
    };
  };

  meta = {
    description = "Client for training a language model on volunteered computers";
    homepage = "https://crowdgpt.net";
    license = lib.licenses.gpl3Only;
    maintainers = with lib.maintainers; [ colinsane ];
    mainProgram = "crowdgpt";
    platforms = lib.platforms.linux;
    # XXX(2026-12-25): musl is blocked on python3Packages.sentencepiece
    # XXX(2026-12-25): cross is blocked on python3Packages.torch
    broken =
      stdenv.hostPlatform.isMusl
      || (stdenv.hostPlatform.isAarch64 && stdenv.hostPlatform != stdenv.buildPlatform);
  };
})
