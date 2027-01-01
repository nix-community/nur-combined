{
  buildPythonPackage,
  exifread,
  fastapi,
  fbida,
  httpx,
  jpegoptim,
  lib,
  libjpeg_turbo,
  multipart,
  piexif,
  pillow,
  pydantic,
  pydantic-settings,
  pytestCheckHook,
  python,
  python-multipart,
  pyturbojpeg,
  replaceVars,
  requests,
  requests-mock,
  source,
  stdenv,
  torch,
  ultralytics,
  urllib3,
}:
buildPythonPackage {
  pname = "sgblur";
  version = "0-unstable-${source.date}";
  inherit (source) src;
  pyproject = false;

  patches = [
    ./cpu-only-pytorch-cuda-probe.patch
    ./resolve-bundled-assets.patch
    ./sgblur-package-namespace.patch
    (replaceVars ./use-store-jpeg-tools.patch {
      cjpeg = lib.getExe' libjpeg_turbo "cjpeg";
      djpeg = lib.getExe' libjpeg_turbo "djpeg";
      exiftran =
        if stdenv.hostPlatform.isLinux
        then lib.getExe' fbida "exiftran"
        else "exiftran";
      jpegoptim = lib.getExe jpegoptim;
      jpegtran = lib.getExe' libjpeg_turbo "jpegtran";
      rdjpgcom = lib.getExe' libjpeg_turbo "rdjpgcom";
    })
  ];

  postPatch = ''
    mv src sgblur
    touch sgblur/__init__.py sgblur/detect/__init__.py
    mv models demo.html sgblur/
  '';

  dependencies = [
    exifread
    fastapi
    piexif
    pillow
    pydantic
    pydantic-settings
    python-multipart
    pyturbojpeg
    requests
    torch
    # Requires ultralytics >= 8.4.260 (https://github.com/NixOS/nixpkgs/pull/609992).
    ultralytics
    urllib3
  ];

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/${python.sitePackages}"
    cp -r sgblur "$out/${python.sitePackages}/"

    runHook postInstall
  '';

  nativeCheckInputs = [
    httpx
    multipart
    pytestCheckHook
    requests-mock
  ];

  preCheck = ''
    # Ensure pytest imports the installed module rather than the source tree.
    rm -rf sgblur
    mkdir -p "$TMPDIR/matplotlib" "$TMPDIR/ultralytics"
    export HOME="$TMPDIR"
    export MPLCONFIGDIR="$TMPDIR/matplotlib"
    export YOLO_CONFIG_DIR="$TMPDIR/ultralytics"
  '';

  pythonImportsCheck = ["sgblur.blur.blur_api"];

  passthru = {
    inherit (torch) cudaSupport cudaCapabilities;
  };

  meta = {
    description = "Panoramax Speedy Gonzales blurring and detection API";
    homepage = "https://gitlab.com/panoramax/server/sgblur";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [attila];
    platforms = with lib.platforms; linux ++ lib.optionals (!torch.cudaSupport) darwin;
    sourceProvenance = [lib.sourceTypes.fromSource];
  };
}
