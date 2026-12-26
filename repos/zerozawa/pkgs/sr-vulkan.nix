{
  lib,
  python313Packages,
  fetchPypi,
  vulkan-loader,
  llvmPackages,
  patchelf,
  runCommand,
  autoPatchelfHook,
  sr-vulkan-models ? [ ],
  ...
}:
let
  # 3.2.0 的预编译 wheel 链接 libomp.so.5（LLVM OpenMP 旧 SONAME），nixpkgs 的
  # llvmPackages.openmp 只提供 SONAME 为 libomp.so 的库；复制一份并改写 SONAME
  # 供 autoPatchelf 匹配与运行时加载。
  libomp5 = runCommand "libomp.so.5" { nativeBuildInputs = [ patchelf ]; } ''
    mkdir -p $out/lib
    install -m755 ${llvmPackages.openmp}/lib/libomp.so $out/lib/libomp.so.5
    patchelf --set-soname libomp.so.5 $out/lib/libomp.so.5
  '';
in
python313Packages.buildPythonPackage rec {
  pname = "sr-vulkan";
  version = "3.2.0";
  format = "wheel";

  src = fetchPypi {
    pname = "sr_vulkan";
    inherit version;
    hash = "sha256-BaouyglcPLAZ6H3yemlVs3BSIEw9gSaE71gxVrSQztM=";
    format = "wheel";
    dist = "cp38";
    python = "cp38";
    abi = "abi3";
    platform = "manylinux_2_28_x86_64";
  };

  nativeBuildInputs = [ autoPatchelfHook ];
  propagatedBuildInputs = [
    vulkan-loader
    libomp5
  ];

  postInstall = lib.optionalString (sr-vulkan-models != [ ]) ''
    # Create symlinks to model packages in sr_vulkan's site-packages
    # so the binary can find them at ../sr_vulkan_model_*/models/
    for site_packages in $out/lib/python*/site-packages; do
      if [ -d "$site_packages/sr_vulkan" ]; then
        for model in ${toString sr-vulkan-models}; do
          for model_path in $model/lib/python*/site-packages/sr_vulkan_model_*; do
            if [ -d "$model_path" ]; then
              ln -s "$model_path" "$site_packages/"
            fi
          done
        done
      fi
    done
  '';

  meta = with lib; {
    description = "A cross-platform Python C extension for image/video super-resolution and multi-format image conversion powered by ncnn (Vulkan GPU & CPU), integrating four engines";
    homepage = "https://github.com/tonquer/waifu2x-vulkan";
    license = licenses.mit;
    platforms = [ "x86_64-linux" ];
    sourceProvenance = with sourceTypes; [ binaryNativeCode ];
  };
}
