{
  lib,
  stdenvNoCC,
  stdenv,
  fetchurl,
  patchelf,
  makeWrapper,
  git,
  procps,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "hapi";
  version = "0.37.3";
  src = fetchurl {
    url = "https://github.com/tiann/hapi/releases/download/v${finalAttrs.version}/hapi-linux-x64-baseline.tar.gz";
    hash = "sha256-jLVByWXepyF+ewmd7y+KT2sVZ1JJYCJFVcrQevHdWR8=";
  };
  sourceHash = "sha256-+4xFy77hqgK1HyUyJnbQpU34d1SWSlRpbEsu0YEHhj4=";
  licenseSource = fetchurl {
    name = "source-v${finalAttrs.version}.tar.gz";
    url = "https://codeload.github.com/tiann/hapi/tar.gz/refs/tags/v${finalAttrs.version}";
    hash = finalAttrs.sourceHash;
  };

  nativeBuildInputs = [ patchelf makeWrapper ];
  sourceRoot = ".";
  dontBuild = true;
  # Only the glibc interpreter needs adjustment. Preserve the embedded Bun payload.
  dontStrip = true;
  dontPatchELF = true;
  installPhase = ''
    runHook preInstall
    install -Dm755 hapi "$out/libexec/hapi"
    patchelf --set-interpreter "${stdenv.cc.bintools.dynamicLinker}" "$out/libexec/hapi"
    makeWrapper "$out/libexec/hapi" "$out/bin/hapi" \
      --suffix PATH : "${lib.makeBinPath [ git procps ]}" \
      --set-default HAPI_IOS_PUSH off \
      --set-default HAPI_ANDROID_PUSH off
    mkdir -p "$out/share/licenses/hapi"
    tar -xzf "$licenseSource" --strip-components=1 -C "$out/share/licenses/hapi" "hapi-$version/LICENSE"
    runHook postInstall
  '';

  # 'hub --help' starts the server. Only inspect its top-level command listing.
  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    export HOME="$TMPDIR/home" HAPI_HOME="$TMPDIR/home/.hapi"
    mkdir -p "$HAPI_HOME"
    "$out/bin/hapi" --version | grep -Fx "hapi version: $version"
    "$out/bin/hapi" --help > help.txt
    grep -F 'hapi hub' help.txt
    "$out/bin/hapi" runner --help | grep -F 'hapi runner start'
    runHook postInstallCheck
  '';

  meta = {
    description = "Local-first coding agent CLI, web hub and runner";
    homepage = "https://github.com/tiann/hapi";
    license = lib.licenses.agpl3Only;
    mainProgram = "hapi";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
