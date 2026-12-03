{
  sources,
  version,
  sourceRoot,
  lib,
  runCommand,
  unzip,
}:
runCommand "${sources.pname}-${version}-${sourceRoot}"
  {
    inherit (sources) src;
    inherit sourceRoot;

    nativeBuildInputs = [ unzip ];

    meta = {
      homepage = "https://github.com/Digger1955/dxvk-gplasync-lowlatency";
      description = ''Vulkan 1.3-based implementation of D3D8, D3D9, D3D10, D3D11 with "Async" and "Low Latency" features for real-world usage '';
      license = lib.licenses.zlib;
      sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
      maintainers = with lib.maintainers; [ ccicnce113424 ];
    };
  }
  ''
    unzip -q "$src" "$sourceRoot/*.dll"
    install -Dm644 "$sourceRoot"/*.dll -t $out/bin
  ''
