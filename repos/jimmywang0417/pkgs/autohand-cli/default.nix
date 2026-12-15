{
  lib,
  stdenv,
  stdenvNoCC,
  fetchurl,
  patchelf,
  makeWrapper,
  git,
  ripgrep,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "autohand-cli";
  version = "0.9.15";

  # The tarball also includes the separately developed ahtraces collector.
  # Fetch just the standalone CLI, without invoking the upstream installer.
  src = fetchurl {
    url = "https://github.com/autohandai/code-cli/releases/download/v${finalAttrs.version}/autohand-linux-x64";
    hash = "sha256-0nUH47ZEfAo/P+j9qdfaW+ZRnKPBJTTxLAnOZVs3pMQ=";
  };
  sourceHash = "sha256-ENCH2r8HU9L0IGC1AMrP232bqHQMXvzliZP1rjI0ffY=";
  licenseSource = fetchurl {
    url = "https://codeload.github.com/autohandai/code-cli/tar.gz/refs/tags/v${finalAttrs.version}";
    hash = finalAttrs.sourceHash;
  };

  dontUnpack = true;
  dontConfigure = true;
  dontBuild = true;
  # This Bun binary links only glibc. Leave the embedded JS and resources intact.
  dontStrip = true;
  dontPatchELF = true;
  nativeBuildInputs = [
    patchelf
    makeWrapper
  ];

  installPhase = ''
    runHook preInstall
    install -Dm755 "$src" "$out/bin/autohand"
    patchelf --set-interpreter "${stdenv.cc.bintools.dynamicLinker}" "$out/bin/autohand"
    wrapProgram "$out/bin/autohand" \
      --set AUTOHAND_SKIP_UPDATE_CHECK 1 \
      --prefix PATH : "${lib.makeBinPath [ git ripgrep ]}"
    mkdir -p "$out/share/licenses/autohand-cli"
    tar -xzf "$licenseSource" --strip-components=1 -C "$out/share/licenses/autohand-cli" \
      "code-cli-$version/LICENSE" "code-cli-$version/COMMERCIAL.md"
    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    export HOME="$TMPDIR/home" XDG_CONFIG_HOME="$TMPDIR/config" XDG_CACHE_HOME="$TMPDIR/cache"
    export AUTOHAND_OFFLINE=1 AUTOHAND_SKIP_PING=1 AUTOHAND_DISABLE_AUTO_REPORT=1
    mkdir -p "$HOME"
    "$out/bin/autohand" --version | grep -F "$version"
    "$out/bin/autohand" --help >help
    grep -iw acp help
    runHook postInstallCheck
  '';

  meta = {
    description = "Autohand terminal coding agent with ACP support";
    homepage = "https://github.com/autohandai/code-cli";
    # COMMERCIAL.md imposes an additional revenue-based restriction.
    license = lib.licenses.unfree;
    mainProgram = "autohand";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
