{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  python3,
  xz,
  src,
  version,
}:

let
  nvdisasmArchive = fetchurl {
    url = "https://developer.download.nvidia.com/compute/cuda/redist/cuda_nvdisasm/linux-x86_64/cuda_nvdisasm-linux-x86_64-12.8.90-archive.tar.xz";
    hash = "sha256-isY/QHnEdwfslYrzqXzusYGU4WgnonZgWPWHL2w0Eq4=";
  };

  nvccArchive = fetchurl {
    url = "https://developer.download.nvidia.com/compute/cuda/redist/cuda_nvcc/linux-x86_64/cuda_nvcc-linux-x86_64-12.8.93-archive.tar.xz";
    hash = "sha256-mWGzSEtrcTFAY3CaT5UpZU+WeCrTnnK/HgDwcNuCENM=";
  };
in
stdenv.mkDerivation {
  pname = "kar-recomp-sm86-spec";
  inherit src version;

  nativeBuildInputs = [
    autoPatchelfHook
    python3
    xz
  ];

  buildInputs = [
    stdenv.cc.cc.lib
  ];

  dontConfigure = true;

  buildPhase = ''
    runHook preBuild

    mkdir -p nvidia-cache/bin
    tar -xJf ${nvdisasmArchive} --strip-components=2 -C nvidia-cache/bin \
      cuda_nvdisasm-linux-x86_64-12.8.90-archive/bin/nvdisasm
    tar -xJf ${nvccArchive} --strip-components=2 -C nvidia-cache/bin \
      cuda_nvcc-linux-x86_64-12.8.93-archive/bin/ptxas
    chmod 755 nvidia-cache/bin/nvdisasm nvidia-cache/bin/ptxas
    autoPatchelf nvidia-cache/bin

    mkdir -p spec-out
    python3 sm86/spec/spec.py \
      --out "$PWD/spec-out" \
      --cache "$PWD/nvidia-cache" \
      --cc "$CC"

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p "$out"
    cp -r spec-out/. "$out/"
    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
        runHook preInstallCheck
        PYTHONPATH="$PWD/sm86/decode" python3 -c "
    import sass_spec
    spec = sass_spec.Spec('$out/instructions.json')
    assert len(spec.classes) > 0, 'empty SM86 spec'
    print(f'verified SM86 spec: {len(spec.classes)} instruction classes')
    "
        runHook postInstallCheck
  '';

  meta = {
    description = "SM86 SASS encoding specification generated from CUDA 12.8 nvdisasm for kar-recomp";
    homepage = "https://gitlab.com/gooner-team/kar-recomp";
    license = lib.licenses.unfreeRedistributable;
    platforms = [ "x86_64-linux" ];
  };
}
