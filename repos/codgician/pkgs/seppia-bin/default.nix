{
  lib,
  stdenv,
  stdenvNoCC,
  fetchurl,
  autoPatchelfHook,
  addDriverRunpath,
  versionCheckHook,
  cudaVariant ? "cu134",
}:

let
  variants = {
    cu134 = {
      hash = "sha256-G69Q51XqrTziwT9iMniPhFuHBUIkwmcWpjs62L1Aa8c=";
      minDriverVersion = "580";
    };
    cu128 = {
      hash = "sha256-hTv3/h1P8TRcOkcGE4icfFevAAn86xx0WGDVhxarvJw=";
      minDriverVersion = "570";
    };
  };
  variant = variants.${cudaVariant} or (throw "seppia-bin: unsupported cudaVariant ${cudaVariant}");

  fetchArchive =
    name: hash: version:
    fetchurl {
      url = "https://github.com/sfumato-ai/seppia/releases/download/v${version}/seppia-linux-x86_64-${name}.tar.gz";
      inherit hash;
    };
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "seppia-bin";
  version = "0.8.5";

  src = fetchArchive cudaVariant variant.hash finalAttrs.version;

  # Not part of the release archive.
  dashboard = fetchurl {
    url = "https://raw.githubusercontent.com/sfumato-ai/seppia/v${finalAttrs.version}/deploy/grafana/seppia-dashboard.json";
    hash = "sha256-Hz1tRwCMDuRId76snccmWtVx2J7iil740MoAxCvRwLg=";
  };

  sourceRoot = ".";

  nativeBuildInputs = [ autoPatchelfHook ];
  # The bundled CUDA runtime links libstdc++ dynamically; seppia itself does not.
  buildInputs = [ (lib.getLib stdenv.cc.cc) ];
  # libcuda.so.1 and libnvidia-ml.so.1 are dlopened from the host driver.
  appendRunpaths = [ "${addDriverRunpath.driverLink}/lib" ];

  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;

  installPhase = ''
    runHook preInstall

    install -Dm755 -t $out/bin bin/seppia
    # The archive also carries static libraries and CMake files for embedding.
    install -Dm644 -t $out/lib lib/libcudart.so.* lib/libcublasLt.so.*
    install -Dm644 -t $out/share/doc/seppia LICENSE THIRD_PARTY_NOTICES.txt
    install -Dm644 $dashboard $out/share/grafana/dashboards/seppia.json

    runHook postInstall
  '';

  doInstallCheck = true;
  nativeInstallCheckInputs = [ versionCheckHook ];

  passthru = {
    inherit (variant) minDriverVersion;

    # Lets the update script refresh the hash of the archive that `src` does not use.
    cu128Archive = fetchArchive "cu128" variants.cu128.hash finalAttrs.version;
    updateScript = ./update.sh;
  };

  meta = {
    description = "Local LLM inference server in C++ and CUDA for consumer NVIDIA GPUs";
    homepage = "https://github.com/sfumato-ai/seppia";
    changelog = "https://github.com/sfumato-ai/seppia/releases/tag/v${finalAttrs.version}";
    license = with lib.licenses; [
      bsl11
      nvidiaCudaRedist
    ];
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    maintainers = with lib.maintainers; [ codgician ];
    mainProgram = "seppia";
  };
})
