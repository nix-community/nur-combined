{
  lib,
  stdenv,
  fetchurl,
  fetchPnpmDeps,
  pnpm_12,
  pnpmConfigHook,
  nodejs,
  autoPatchelfHook,
  makeWrapper,
  versionCheckHook,
}:

stdenv.mkDerivation (finalAttrs: {
  __structuredAttrs = true;
  strictDeps = true;
  dontBuild = true;
  dontStrip = true;

  pname = "vite-plus-bin";
  version = "1.12.0";

  src = fetchurl {
    url = "https://github.com/voidzero-dev/vite-plus/releases/download/v${finalAttrs.version}/vp-x86_64-unknown-linux-gnu.tar.gz";
    hash = "sha256-6htt2AOsycTcTPYXJfYpNekmpgkl1PYP8dd73QWNTE0=";
  };

  sourceRoot = ".";
  # The release bundles the pnpm lockfile for the global CLI's JS toolchain.
  postUnpack = ''
    cp vp-install-lock.yaml pnpm-lock.yaml
    echo '{"dependencies":{"vite-plus":"${finalAttrs.version}"}}' > package.json
  '';

  pnpmDeps = fetchPnpmDeps {
    inherit (finalAttrs)
      pname
      version
      src
      sourceRoot
      postUnpack
      ;
    pnpm = pnpm_12;
    fetcherVersion = 5;
    # Only fetch native bindings for the release's target platform.
    prePnpmInstall = "export pnpm_config_force_ignores_platform=false";
    hash = "sha256-4iBHwnzJSVb4YcoOw9GrTSZQj9XVJYMqPoi0zpiebwM=";
  };

  nativeBuildInputs = [
    pnpm_12
    pnpmConfigHook
    nodejs
    autoPatchelfHook
    makeWrapper
  ];
  buildInputs = [ stdenv.cc.cc.lib ];

  installPhase = ''
    runHook preInstall

    # Templates copied from the read-only Nix store must be editable.
    substituteInPlace node_modules/vite-plus/dist/create/bin.js \
      --replace-fail 'fs.copyFileSync(src, dest);' \
        '{ fs.copyFileSync(src, dest); fs.chmodSync(dest, fs.statSync(src).mode | 0o200); }'

    prefix="$out/lib/vite-plus"
    mkdir -p "$prefix/bin"
    cp -r vp vp-install-lock.yaml toolchain.json sync-versions "$prefix/bin/"
    mv node_modules "$prefix/"

    makeWrapper "$prefix/bin/vp" "$out/bin/vp" \
      --inherit-argv0 \
      --prefix PATH : ${lib.makeBinPath [ nodejs ]} \
      --set-default VP_NODE_MANAGER no \
      --set-default VP_PM_MANAGER no \
      --set VP_SELF_SETUP_NO_MODIFY_PATH 1
    ln -s vp "$out/bin/vpr"
    ln -s vp "$out/bin/vpx"

    runHook postInstall
  '';

  doInstallCheck = true;
  nativeInstallCheckInputs = [ versionCheckHook ];
  postInstallCheck = ''
    export VP_HOME="$TMPDIR/vp-home"
    node ${./tests.mjs} "$out" "${finalAttrs.version}"
  '';

  meta = {
    description = "Unified toolchain and entry point for web development";
    homepage = "https://github.com/voidzero-dev/vite-plus";
    changelog = "https://github.com/voidzero-dev/vite-plus/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ merrkry ];
    mainProgram = "vp";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
