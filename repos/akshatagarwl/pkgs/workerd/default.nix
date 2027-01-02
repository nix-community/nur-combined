/**
  workerd (Apache-2.0), the runtime behind Cloudflare Workers.

  Exception to building from source: it is a Bazel build of V8 and more, which
  nixpkgs does not do either (its wrangler carries an older prebuilt one). This is
  Cloudflare's own release from npm, built by cloudflare/workerd's workflow.
*/
{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
}: let
  platforms = {
    aarch64-darwin = {
      name = "darwin-arm64";
      hash = "sha512-qmB2NurL7/3CyN3KfWPTZrxVpb9LFiC58CsPEaM8DRui17j2X+9BOoV6ZcZWA0Z4XyLq6FLMK2ZyxgbGnoXloA==";
    };
    aarch64-linux = {
      name = "linux-arm64";
      hash = "sha512-lAYIEOLyw8ziLLf6SLlRBUD3biZUOukAl3dZUhPakYKSEyV4GRI3SSk7HTq3X5EulzKinW733OFj07HGyCJXrA==";
    };
    x86_64-linux = {
      name = "linux-64";
      hash = "sha512-Di3nZ2r1RhSyEeYjOapEU/cWH0GzyNxqjBPJWOnL9sBkmmitHKJB+oEcB0FAIz3Wmm+tBywm2iNFy23OziG/NA==";
    };
  };
  platform = platforms.${stdenv.hostPlatform.system} or (throw "workerd: no release for ${stdenv.hostPlatform.system}");
in
  stdenv.mkDerivation (finalAttrs: {
    pname = "workerd";
    version = "1.20261229.1";

    src = fetchurl {
      url = "https://registry.npmjs.org/@cloudflare/workerd-${platform.name}/-/workerd-${platform.name}-${finalAttrs.version}.tgz";
      inherit (platform) hash;
    };

    nativeBuildInputs = lib.optional stdenv.hostPlatform.isLinux autoPatchelfHook;
    buildInputs = lib.optional stdenv.hostPlatform.isLinux stdenv.cc.cc.lib;

    dontConfigure = true;
    dontBuild = true;
    # Stripping breaks the signature on macOS.
    dontStrip = true;

    installPhase = ''
      runHook preInstall
      install -Dm755 bin/workerd $out/bin/workerd
      runHook postInstall
    '';

    doInstallCheck = true;
    installCheckPhase = ''
      runHook preInstallCheck
      $out/bin/workerd --version
      runHook postInstallCheck
    '';

    meta = {
      description = "JavaScript and WebAssembly runtime that powers Cloudflare Workers";
      homepage = "https://github.com/cloudflare/workerd";
      license = lib.licenses.asl20;
      maintainers = with lib.maintainers; [akshatagarwl];
      mainProgram = "workerd";
      platforms = lib.attrNames platforms;
      sourceProvenance = [lib.sourceTypes.binaryNativeCode];
    };
  })
