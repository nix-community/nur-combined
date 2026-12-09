{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  ncurses,
  zlib,
  nix-update-script,
  sources ? {
    x86_64-linux = {
      hash = "sha256-t2HjoHIduunAmgBZ5f2yv5F9G0qKe0MPs7Wq+wmEssQ=";
      arch = "x86_64";
    };
    aarch64-linux = {
      hash = "sha256-9+JD3/VNYLzFdulNYWa2n0EPJQCuSpzu80MVvhDneXE=";
      arch = "arm64";
    };
  },
  source ? sources.${stdenv.hostPlatform.system},
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "wasi-sdk";
  version = "34.0";

  src = fetchurl {
    url = "https://github.com/WebAssembly/wasi-sdk/releases/download/wasi-sdk-${lib.versions.major finalAttrs.version}/wasi-sdk-${finalAttrs.version}-${source.arch}-linux.tar.gz";
    inherit (source) hash;
  };

  nativeBuildInputs = [ autoPatchelfHook ];
  buildInputs = [
    stdenv.cc.cc.lib
    ncurses
    zlib
  ];

  dontConfigure = true;
  dontBuild = true;
  installPhase = ''
    runHook preInstall
    cp -r . "$out"
    runHook postInstall
  '';

  # TODO: add subpackages properly
  passthru.updateScript = nix-update-script { };

  meta = {
    description = "WASI-enabled WebAssembly C/C++ toolchain";
    homepage = "https://github.com/WebAssembly/wasi-sdk";
    license = lib.licenses.asl20;
    maintainers = with lib.maintainers; [ bartoostveen ];
    mainProgram = "clang";
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    platforms = lib.platforms.linux;
  };
})
