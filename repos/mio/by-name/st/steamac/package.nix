{
  lib,
  fetchFromGitHub,
  fetchurl,
  applyPatches,
  callPackage,
}:

let
  version = "1.11.1";
  src = fetchFromGitHub {
    owner = "fxgl";
    repo = "steamac";
    rev = "v${version}";
    hash = "sha256-Om8PrK1g7nlRMDsPXHB4c+PpAQjVWuPUMY7g5autCWg=";
  };

  libepoxy = callPackage ./libepoxy.nix { };

  moltenvkSrc = fetchFromGitHub {
    owner = "utmapp";
    repo = "MoltenVK";
    rev = "05604465d691118cfd20f53a48ecf1aad9c12f93";
    hash = "sha256-fVIJ7kihxxmQ8eEiIEHsAFUe/JiEQ4p4xkxYw2WuJMU=";
  };

  spirvCrossSrc = applyPatches {
    name = "SPIRV-Cross-steamac";
    src = fetchFromGitHub {
      owner = "utmapp";
      repo = "SPIRV-Cross";
      rev = "939b40b33a44443c404c4078823c406e3c94866f";
      hash = "sha256-YeiKovpy41nXCn0jbMbTi0Y/3VxUitFrDaHfyxGsQEU=";
    };
    patches = lib.sort (a: b: a < b) (
      builtins.filter (p: lib.hasSuffix ".patch" p) (
        lib.filesystem.listFilesRecursive "${src}/host/moltenvk/patches/spirv-cross"
      )
    );
  };

  spirvCross = callPackage ./spirv-cross.nix { inherit spirvCrossSrc; };

  moltenvk = callPackage ./moltenvk.nix {
    steamacSrc = src;
    inherit moltenvkSrc spirvCross;
  };

  virglrendererSrc = callPackage ./virglrenderer-src.nix { steamacSrc = src; };

  virglrenderer = callPackage ./virglrenderer.nix {
    inherit virglrendererSrc libepoxy;
    # The venus-protocol.wrap pins v1.1.3.
    venusProtocol = fetchurl {
      url = "https://gitlab.freedesktop.org/virgl/venus-protocol/-/archive/ca19b6358d7cc491bc3e4de76f04c6700876a8fa/venus-protocol-ca19b6358d7cc491bc3e4de76f04c6700876a8fa.tar.gz";
      hash = "sha256-7OKYz6SahpxhrZf/Mngl+KXpX9oVBoZIxQoO496qd6s=";
    };
  };

  libkrunVersion = "1.19.8";

  libkrunSrc = fetchFromGitHub {
    owner = "libkrun";
    repo = "libkrun";
    rev = "v${libkrunVersion}";
    hash = "sha256-JcMkgtoNlY2cK32ZjlyGCne2gIWXTSqQSEiOadUSd4E=";
  };

  libkrunSysroot = callPackage ./libkrun-sysroot.nix { inherit libkrunSrc; };

  libkrun = callPackage ./libkrun.nix {
    steamacSrc = src;
    inherit
      libkrunVersion
      libkrunSrc
      libkrunSysroot
      libepoxy
      virglrenderer
      ;
  };

  launchGvproxy = callPackage ./gvproxy.nix { };
  launchDesync = callPackage ./desync.nix { };

  # The signed release supplies the Linux guest images (see guest-images.nix).
  releaseDmg = fetchurl {
    url = "https://github.com/fxgl/steamac/releases/download/v${version}/FX-Steam-Launcher-${version}.dmg";
    hash = "sha256-tN+tiWjBCW0t6FBmc0rc+SHYB6gdzB4xq9v9Xq+cvA4=";
  };

  guestImages = callPackage ./guest-images.nix { inherit version releaseDmg; };

  launcherSources = callPackage ./launcher-sources.nix { };

  swiftpmDeps = callPackage ./swiftpm-deps.nix { steamacSrc = src; };

in
callPackage ./launcher.nix {
  steamacSrc = src;
  inherit
    version
    launcherSources
    swiftpmDeps
    libepoxy
    virglrendererSrc
    virglrenderer
    moltenvk
    libkrun
    guestImages
    ;
  gvproxy = launchGvproxy;
  desync = launchDesync;
}
