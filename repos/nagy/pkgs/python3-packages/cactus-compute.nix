{
  lib,
  pkgs,
  fetchPypi,
  fetchurl,
  buildPythonPackage,
  python,
  unzip,

  # build-system
  setuptools,

  # dependencies
  huggingface-hub,
  pillow,
  pydantic,

  # optional dependencies
  flax,
  jax,
  jaxlib,
  numpy,
  optax,
  safetensors,
  sentencepiece,
  sounddevice,
  soxr,
}:

let
  # The client downloads an engine and model weights from Hugging Face on
  # first use.  Pin both instead.  The engine is the `v4.2.2` Hugging Face
  # tag, which is the commit that cactus/agent/fetch.py pins; the hash is the
  # real pin, so a moved tag fails the build instead of changing the engine.
  engineVersion = "4.2.2";

  # The engine is published as a wheel whose only real payload is
  # libcactus.so.  There is no public source for this 4.x runtime:
  # cactus-compute/cactus is Python only, and cactus-compute/engine is the
  # older cactus-engine SDK with an incompatible C API.
  engineWheel = fetchurl {
    url = "https://huggingface.co/Cactus-Compute/cactus/resolve/v${engineVersion}/releases/${engineVersion}/python/cactus_runtime-${engineVersion}-py3-none-manylinux2014_x86_64.whl";
    hash = "sha256-tN0NNcdVglBGyzVZDzQNVaza4rFSHczFcTSQSURqWUQ=";
  };

  # Hashes are the MODEL_SHA256 values in cactus/agent/fetch.py.
  weights = {
    # needle3.cact, 33.7 MiB
    needle3 = fetchurl {
      url = "https://huggingface.co/Cactus-Compute/needle3/resolve/d6c7d6a2e9655505e0f8e23339356dd1705900eb/needle3.cact";
      hash = "sha256-ydkV7KKC7ULRoJsUO1kq20zGdE/+LSlK31z8VUgXDDg=";
    };
    # whistle.cact, 16.1 MiB
    whistle = fetchurl {
      url = "https://huggingface.co/Cactus-Compute/whistle/resolve/88cb00eeb8928ddbcd410b491584f938ba030b07/whistle.cact";
      hash = "sha256-tuAvBIVorF0BogQlVsZYBh5pmsvAqioUOfUvPUYd/+s=";
    };
    # mirage.cact, 20.6 MiB
    mirage = fetchurl {
      url = "https://huggingface.co/Cactus-Compute/mirage/resolve/76c1e9e53381aca8fc3843c636216c96ff220122/mirage.cact";
      hash = "sha256-Qkmg91FScv92uUFL7BfX59r4SxW2bH+08X/OHmb58jc=";
    };
  };
in
buildPythonPackage (finalAttrs: {
  pname = "cactus-compute";
  version = "4.3.1";
  pyproject = true;

  src = fetchPypi {
    pname = "cactus_compute";
    inherit (finalAttrs) version;
    hash = "sha256-OBRG0//UA/yAbFXU1IodXd0GjuTv4v9Y4ToSIXCFs6A=";
  };

  nativeBuildInputs = [ unzip ];

  build-system = [ setuptools ];

  dependencies = [
    huggingface-hub
    pillow
    pydantic
  ];

  # fetch_weights() gets the model list, then returns a pinned store path
  # before it can download.  The CACTUS_*_WEIGHTS override above that line
  # still wins, and checkpoints from `cactus finetune` still download.
  # --replace-fail turns upstream drift into a build error.  $'...' is used
  # for the multi-line anchors because Nix does not expand \n in '' strings.
  postPatch = ''
    substituteInPlace cactus/agent/fetch.py \
      --replace-fail 'BASE_WEIGHTS = {' \
      $'NIX_WEIGHTS = {3: "${weights.needle3}", WHISTLE: "${weights.whistle}", MIRAGE: "${weights.mirage}"}\nBASE_WEIGHTS = {' \
      --replace-fail $'        return os.fspath(override)\n    _register_download(key)' \
      $'        return os.fspath(override)\n    return NIX_WEIGHTS[key]'
  '';

  # runtime._library_path() prefers libcactus.so sitting next to the package,
  # so the engine needs no patching, just unpacking.
  postInstall = ''
    unzip -j ${engineWheel} cactus/libcactus.so -d $out/${python.sitePackages}/cactus
  '';

  # `metal` and `compare` need jax-metal and whisper-normalizer, which
  # nixpkgs does not package.
  passthru.optional-dependencies = {
    train = [
      flax
      jax
      jaxlib
      numpy
      optax
      safetensors
      sentencepiece
      soxr
    ];
    gpu = [ jax ];
    mic = [
      numpy
      sounddevice
      soxr
    ];
  };

  pythonImportsCheck = [ "cactus" ];

  passthru.updateScript = pkgs.nix-update-script { };

  meta = {
    description = "Local voice, vision, agents and quantized language-model inference";
    homepage = "https://pypi.org/project/cactus-compute/";
    license = lib.licenses.asl20;
    # The Python code is the upstream sdist; libcactus.so and the three
    # .cact weight archives are vendor-built binaries with no published
    # source.
    sourceProvenance = with lib.sourceTypes; [
      fromSource
      binaryNativeCode
    ];
    # The pinned engine is a glibc x86_64 wheel; the client downloads other
    # platforms itself at runtime.
    platforms = [ "x86_64-linux" ];
    maintainers = with lib.maintainers; [ nagy ];
    mainProgram = "cactus";
  };
})
