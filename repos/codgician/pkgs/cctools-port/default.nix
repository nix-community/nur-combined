{
  lib,
  fetchFromGitHub,
  libtapi,
  libuuid,
  llvmPackages,
  openssl,
  swift-corelibs-libdispatch,
}:

let
  # ld64 is written with Clang's blocks.
  inherit (llvmPackages) stdenv;

  libdispatch = swift-corelibs-libdispatch.override {
    inherit stdenv;
    useSwift = false;
  };

  # The library alone, for which the build forgets the header of vt_gen. Its list
  # of exported symbols spells the names of libc++'s strings.
  tapi = libtapi.overrideAttrs (old: {
    outputs = [
      "out"
      "dev"
    ];
    postPatch = old.postPatch + ''
      sed -i -E 's/^(_ZNK?4tapi2v119LinkerInterfaceFile).*/\1*/' \
        tapi/tools/libtapi/libtapi.exports
    '';
    preBuild = "ninja vt_gen";
    ninjaFlags = [ "libtapi" ];
    installTargets = [
      "install-libtapi"
      "install-tapi-headers"
    ];
    postInstall = "";
  });
in
# Apple's linker and object tools. LLVM's linker makes neither arm64e programs
# nor kernel extensions.
stdenv.mkDerivation (finalAttrs: {
  pname = "cctools-port";
  version = "1035.1.102-ld64-957.1";

  src = fetchFromGitHub {
    owner = "tpoechtrager";
    repo = "cctools-port";
    rev = "5ec5edcfb70adaa1473b83543c13622c8df8b829";
    hash = "sha256-b/lgpMYFBnzeZ/N/G77j8PdmivYfvd8B85KFvxHOdGU=";
  };

  sourceRoot = "${finalAttrs.src.name}/cctools";

  patches = [ ./small-objc-stubs.patch ];

  strictDeps = true;
  enableParallelBuilding = true;

  buildInputs = [
    libdispatch
    libuuid
    openssl
    tapi
  ];

  # libtapi's headers leave this one out.
  env.NIX_CFLAGS_COMPILE = "-include stdint.h";

  configurePlatforms = [ ];
  configureFlags = [
    "--target=arm64-apple-darwin"
    "--disable-lto-support"
    "--disable-xar-support"
  ];

  # Without libtapi, configure goes on and leaves out the reading of SDKs.
  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    $out/bin/arm64-apple-darwin-ld -v 2>&1 | grep 'TAPI support using'
    runHook postInstallCheck
  '';

  meta = {
    description = "Apple's ld64 linker and cctools, ported to Linux";
    homepage = "https://github.com/tpoechtrager/cctools-port";
    license = lib.licenses.apple-psl20;
    sourceProvenance = with lib.sourceTypes; [ fromSource ];
    platforms = [ "aarch64-linux" ];
    maintainers = with lib.maintainers; [ codgician ];
    mainProgram = "arm64-apple-darwin-ld";
  };
})
