# MLX from the official PyPI wheels instead of the nixpkgs source build.
#
# nixpkgs builds mlx with MLX_BUILD_METAL=OFF because Apple's `metal` shader
# compiler is closed-source and unavailable in the sandbox, so the nixpkgs
# package silently runs on CPU (~0 tok/s for 35B models). The PyPI wheels ship
# libmlx.dylib plus a prebuilt mlx.metallib, all MIT-licensed.
#
# Upstream split the distribution: the `mlx` wheel is a thin frontend whose
# core.cpython-*.so loads `@loader_path/lib/libmlx.dylib`, and the `mlx-metal`
# wheel drops libmlx.dylib + mlx.metallib into that same `mlx/lib/` directory.
# Both wheels must therefore land in ONE store path; two separate packages
# would break the @loader_path lookup across site-packages roots.
{
  lib,
  buildPythonPackage,
  fetchurl,
  python,
  unzip,
}:

let
  version = "0.32.5";

  # Wheels are published per macOS deployment target. 26_0 additionally
  # carries Metal-4 NAX kernels (M5-class GPUs); on M1-M4 the variants are
  # functionally equivalent. Pick the newest your macOS supports.
  platform = "macosx_26_0_arm64";

  wheels = {
    macosx_14_0_arm64 = {
      mlx = {
        url = "https://files.pythonhosted.org/packages/66/ec/6cedcbb4d73cf883318d19f364d77e01895b0c13f58fc6b039d77307fbb4/mlx-${version}-cp314-cp314-macosx_14_0_arm64.whl";
        hash = "sha256-T7737aKfVojn3xI3jr9cFCjUAonYNI+Tq/Sbvurfy9k=";
      };
      mlx-metal = {
        url = "https://files.pythonhosted.org/packages/82/9f/de0f97f5f59cef6335c5a22ce9f262da0f1743f70e7ab080286f5fb3bdee/mlx_metal-${version}-py3-none-macosx_14_0_arm64.whl";
        hash = "sha256-xmLDVDucXaLL4SEmnN8JnRREekjawtTT6Wll3zYpx4c=";
      };
    };
    macosx_15_0_arm64 = {
      mlx = {
        url = "https://files.pythonhosted.org/packages/45/67/8f062c18612193611c88952724f588cb10c9fcbce59ff46a6b2b76b6b1d6/mlx-${version}-cp314-cp314-macosx_15_0_arm64.whl";
        hash = "sha256-kCW9tp7dsmXmgdWyQuCkgqEIxudHEnbp1gyPaKHVJqE=";
      };
      mlx-metal = {
        url = "https://files.pythonhosted.org/packages/28/1a/7c90ef75e831b9cc8ce01b8461d04b05ce9579318c77723131e1097ddfc6/mlx_metal-${version}-py3-none-macosx_15_0_arm64.whl";
        hash = "sha256-TRgDCD0dBAkuuw/bweIEu8bEwd3ONzKiQJsz/zsE4mw=";
      };
    };
    macosx_26_0_arm64 = {
      mlx = {
        url = "https://files.pythonhosted.org/packages/5b/8d/55c78da00de97fa857d1f7b3ecbd30a436a4f702537ef87d24a106048ae2/mlx-${version}-cp314-cp314-macosx_26_0_arm64.whl";
        hash = "sha256-5srjRHzwsUTaGQYSYRgPi97ZWBh6pY6tVHIuLBbSABo=";
      };
      mlx-metal = {
        url = "https://files.pythonhosted.org/packages/e7/a3/d8420d6f61fb704fd14be453eb1993baa01310155783c128739db3d7acd7/mlx_metal-${version}-py3-none-macosx_26_0_arm64.whl";
        hash = "sha256-tjZXyGvNzmNFNnF7JBVGTae5RO8JE0y5bpCz3IrQQ+s=";
      };
    };
  };

  metalWheel = fetchurl wheels.${platform}.mlx-metal;
in

# The wheels are pinned to cp314; bump the urls/hashes when python changes.
assert lib.assertMsg (python.pythonVersion == "3.14")
  "mlx-bin pins cp314 wheels but python is ${python.pythonVersion}";

buildPythonPackage {
  pname = "mlx";
  inherit version;
  format = "wheel";

  src = fetchurl wheels.${platform}.mlx;

  nativeBuildInputs = [ unzip ];

  # Merge the backend wheel into the same site-packages (mlx/lib/*.dylib,
  # mlx.metallib, headers). -o: both wheels ship a few identical stub files.
  postInstall = ''
    unzip -o ${metalWheel} -d $out/${python.sitePackages}
  '';

  # The frontend's Requires-Dist names `mlx-metal`, satisfied by the merge
  # above rather than by a separate nix package.
  dontCheckRuntimeDeps = true;

  # Prebuilt, ad-hoc-signed binaries; stripping would invalidate signatures.
  dontStrip = true;

  pythonImportsCheck = [ "mlx.core" ];

  meta = {
    description = "Array framework for Apple silicon (official wheels with prebuilt Metal kernels)";
    homepage = "https://github.com/ml-explore/mlx";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "aarch64-darwin" ];
  };
}
