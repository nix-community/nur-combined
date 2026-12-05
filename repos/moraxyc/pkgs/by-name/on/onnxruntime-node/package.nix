{
  lib,
  stdenv,
  cmake,
  esbuild,
  nodejs,
  onnxruntime,
  cudaSupport ? onnxruntime.cudaSupport,

  sources,
}:

assert lib.assertMsg (
  cudaSupport -> stdenv.hostPlatform.isLinux
) "onnxruntime-node: CUDA support is only available on Linux";

stdenv.mkDerivation (finalAttrs: {
  pname = "onnxruntime-node";
  inherit (finalAttrs.passthru.onnxruntime) version;
  __structuredAttrs = true;
  strictDeps = true;

  srcs = [
    finalAttrs.passthru.onnxruntime.src
    sources.node-addon-api.src
  ];
  sourceRoot = finalAttrs.passthru.onnxruntime.src.name;

  # The binding's CMakeLists includes node-addon-api from js/node/node_modules.
  postUnpack = ''
    mkdir -p $sourceRoot/js/node/node_modules
    mv package $sourceRoot/js/node/node_modules/node-addon-api
  '';

  nativeBuildInputs = [
    cmake
    esbuild
    nodejs
  ];
  buildInputs = [ finalAttrs.passthru.onnxruntime ];

  # Built without cmake-js, which would download Node headers.
  cmakeDir = "../js/node";
  cmakeFlags = [
    (lib.cmakeFeature "CMAKE_JS_INC" "${nodejs}/include/node")
    (lib.cmakeFeature "NODE_ARCH" stdenv.hostPlatform.node.arch)
    (lib.cmakeFeature "napi_build_version" "6")
    (lib.cmakeFeature "ONNXRUNTIME_BUILD_DIR" "${lib.getLib finalAttrs.passthru.onnxruntime}/lib")
    (lib.cmakeBool "USE_CUDA" cudaSupport)
  ]
  ++ lib.optionals stdenv.hostPlatform.isDarwin [
    (lib.cmakeFeature "CMAKE_SHARED_LINKER_FLAGS" "-undefined dynamic_lookup")
  ];

  # Transpiled per file, not bundled: esbuild cannot leave the binding's computed require alone.
  postBuild = ''
    esbuild ../js/node/lib/*.ts --platform=node --format=cjs --outdir=dist/node
    esbuild ../js/common/lib/*.ts --platform=node --format=cjs --outdir=dist/common
  '';

  installPhase = ''
    runHook preInstall

    pkg=$out/lib/node_modules/onnxruntime-node
    common=$pkg/node_modules/onnxruntime-common
    bindingDir=bin/napi-v6/${stdenv.hostPlatform.node.platform}/${stdenv.hostPlatform.node.arch}
    mkdir -p $pkg $common
    cp -r dist/node $pkg/dist
    cp -r dist/common $common/dist
    install -Dm755 -t $pkg/$bindingDir ../js/node/$bindingDir/onnxruntime_binding.node
    # The binding finds the runtime and provider plugins next to itself ($ORIGIN / @loader_path).
    for lib in ${lib.getLib finalAttrs.passthru.onnxruntime}/lib/libonnxruntime*${stdenv.hostPlatform.extensions.sharedLibrary}*; do
      ln -s "$lib" $pkg/$bindingDir/
    done
    echo '{"name": "onnxruntime-node", "version": "${finalAttrs.version}", "main": "dist/index.js"}' > $pkg/package.json
    echo '{"name": "onnxruntime-common", "version": "${finalAttrs.version}", "main": "dist/index.js"}' > $common/package.json

    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck

    pushd $out/lib/node_modules
    node ${./check.cjs}
    popd

    runHook postInstallCheck
  '';

  disallowedReferences = [ nodejs ];

  passthru = {
    inherit cudaSupport;
    onnxruntime =
      if cudaSupport == onnxruntime.cudaSupport then
        onnxruntime
      else
        onnxruntime.override { inherit cudaSupport; };
  };

  meta = {
    description = "ONNX Runtime Node.js binding linked against the Nixpkgs onnxruntime";
    homepage = "https://github.com/microsoft/onnxruntime/tree/main/js/node";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ moraxyc ];
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
  };
})
