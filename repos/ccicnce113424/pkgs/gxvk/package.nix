{
  lib,
  stdenv,
  fetchFromGitHub,
  meson,
  ninja,
  pkg-config,
  glslang,
  python3,
  hwdata,
  windows,
  nix-update-script,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "gxvk";
  version = "0.1";
  src = fetchFromGitHub {
    owner = "CkNoSFeRaTU";
    repo = "gxvk";
    tag = "v${finalAttrs.version}";
    hash = "sha256-s9y1JtBL237/iPMgzzbcJswC0p+5jzUj68EvCHoCMpI=";
    fetchSubmodules = true;
  };

  separateDebugInfo = true;

  outputs = [
    "bin"
    "out"
  ];

  nativeBuildInputs = [
    python3
  ];

  buildInputs = lib.optionals stdenv.targetPlatform.isWindows [ windows.pthreads ];

  depsBuildBuild = [
    meson
    ninja
    glslang
    hwdata
    pkg-config
  ];

  strictDeps = true;
  __structuredAttrs = true;

  postPatch = ''
    patchShebangs ./
  '';

  mesonBuildType = "release";

  passthru.updateScript = nix-update-script { extraArgs = [ "--use-github-releases" ]; };

  meta = {
    license = lib.licenses.zlib;
    description = "Vulkan-based implementation of 3Dfx Glide for Linux / Wine, spun off from DXVK";
    homepage = "https://github.com/CkNoSFeRaTU/gxvk";
    maintainers = with lib.maintainers; [ ccicnce113424 ];
    platforms = lib.platforms.windows;
    # GCC <13 ends up with an extra dep on mcfg-thread12
    broken = stdenv.cc.isGNU && lib.versionOlder stdenv.cc.version "13";
  };
})
