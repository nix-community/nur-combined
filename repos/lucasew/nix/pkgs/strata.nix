{
  lib,
  unstable,
  fetchFromGitHub,
  cmake,
  ninja,
  pkg-config,
  autoAddDriverRunpath,
  makeWrapper,
  python3,
}:

let
  # Reuse the CUDA 13 closure already in the system for llama-cpp instead of
  # pulling a second libcublas/nvrtc (~800 MiB) from the pinned release.
  cudaPackages = unstable.cudaPackages;
  effectiveStdenv = cudaPackages.backendStdenv;
  # serve.server is text-only and imports jinja2, certifi's TLS fallback and
  # strata_tokenizer (which imports regex at load time); keep numpy/requests
  # and their closure out of its wrapper.
  runtimePython = python3.withPackages (
    ps: with ps; [
      jinja2
      certifi
      regex
    ]
  );
  # strata-prepare's HTTP download and GGUF packing tools need requests + numpy;
  # strata_tokenizer.py (called by iq_pack.py) also needs regex.
  preparePython = python3.withPackages (
    ps: with ps; [
      requests
      certifi
      numpy
      regex
    ]
  );
in
effectiveStdenv.mkDerivation (finalAttrs: {
  pname = "strata";
  version = "0.2.29";

  src = fetchFromGitHub {
    owner = "Niko1221";
    repo = "Strata";
    tag = "v${finalAttrs.version}";
    hash = "sha256-R6x4TS2vj+8aZYD5hf2Jh5QJ5G9BGKelgNyRwxhM6f0=";
  };

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
    cudaPackages.cuda_nvcc
    autoAddDriverRunpath
    makeWrapper
  ];

  buildInputs = [
    cudaPackages.cccl
    cudaPackages.cuda_cudart
    cudaPackages.libcublas
  ];

  cmakeDir = "../engine";

  cmakeFlags = [
    "-DCMAKE_BUILD_TYPE=Release"
    "-DSTRATA_ENABLE_CUDA=ON"
    "-DSTRATA_BUILD_TESTS=OFF"
    "-DSTRATA_EXPERIMENTAL_SM60=OFF"
    "-DSTRATA_NATIVE_EXPERTS=ON"
    "-DSTRATA_PORTABLE=ON"
    "-DSTRATA_Q6K_EXPERTS=ON"
    "-DSTRATA_BUILD_HY4_FLASH=ON"
    "-DSTRATA_GEOMETRY=q4_lite"
    "-DCMAKE_CUDA_ARCHITECTURES=86-real"
  ];

  ninjaFlags = [ "strata" ];

  installPhase = ''
        runHook preInstall

        mkdir -p "$out/bin" "$out/share/strata/terminal"
        install -Dm755 ./strata "$out/bin/strata"
        cat > "$out/bin/BUILD.json" <<'EOF'
    {"version":"0.1.77","backend":"cuda","archs":"86","source":"nix","portable":true,"geometry":"q4_lite"}
    EOF

        cp -r \
          ${finalAttrs.src}/terminal/serve \
          ${finalAttrs.src}/terminal/strata_control \
          ${finalAttrs.src}/terminal/strata_cli \
          ${finalAttrs.src}/terminal/tools \
          ${finalAttrs.src}/terminal/data \
          "$out/share/strata/terminal/"
        install -Dm644 ${finalAttrs.src}/terminal/setup.py "$out/share/strata/terminal/setup.py"
        install -Dm644 ${finalAttrs.src}/terminal/strata.py "$out/share/strata/terminal/strata.py"
        mkdir -p "$out/share/strata/engine/third_party"
        cp -r ${finalAttrs.src}/engine/third_party/strata-gguf-py "$out/share/strata/engine/third_party/"
        install -Dm644 ${./strata-prepare.py} "$out/share/strata/prepare.py"

        makeWrapper ${runtimePython}/bin/python3 "$out/bin/strata-server" \
          --add-flags "-m serve.server" \
          --prefix PYTHONPATH : "$out/share/strata/terminal" \
          --set PYTHONDONTWRITEBYTECODE 1
        makeWrapper ${preparePython}/bin/python3 "$out/bin/strata-prepare" \
          --add-flags "$out/share/strata/prepare.py" \
          --prefix PYTHONPATH : "$out/share/strata/terminal" \
          --set PYTHONDONTWRITEBYTECODE 1

        runHook postInstall
  '';

  meta = {
    description = "Strata inference engine and runtime for Qwen4-35B-A3B";
    homepage = "https://github.com/Niko1221/Strata";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
    mainProgram = "strata";
  };
})
