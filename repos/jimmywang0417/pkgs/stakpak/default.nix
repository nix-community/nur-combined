{ lib, stdenvNoCC, fetchurl }:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "stakpak";
  version = "0.3.88";

  src = fetchurl {
    url = "https://github.com/stakpak/agent/releases/download/v${finalAttrs.version}/stakpak-linux-x86_64.tar.gz";
    hash = "sha256-HpI9a2Mua9p0Oz9IxAkU9leFNHhkfCbQpHcpp3KEkMY=";
  };
  sourceHash = "sha256-f/rjIzptl9S/FCOSznR6cgtslHFyWe5lJ97tkWZO6wA=";
  licenseSource = fetchurl {
    url = "https://codeload.github.com/stakpak/agent/tar.gz/refs/tags/v${finalAttrs.version}";
    hash = finalAttrs.sourceHash;
  };

  # The release contains one statically linked executable at the archive root.
  sourceRoot = ".";
  dontConfigure = true;
  dontBuild = true;
  installPhase = ''
    runHook preInstall
    install -Dm755 stakpak "$out/bin/stakpak"
    mkdir -p "$out/share/licenses/stakpak"
    tar -xzf "$licenseSource" --strip-components=1 -C "$out/share/licenses/stakpak" \
      "agent-$version/LICENSE"
    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    export HOME="$TMPDIR/home" XDG_CONFIG_HOME="$TMPDIR/config"
    mkdir -p "$HOME"
    "$out/bin/stakpak" --version | grep -Fx "stakpak $version"
    "$out/bin/stakpak" --help >help
    grep -qw acp help
    runHook postInstallCheck
  '';

  meta = {
    description = "Terminal-based DevOps agent with an Agent Client Protocol server";
    homepage = "https://github.com/stakpak/agent";
    license = lib.licenses.asl20;
    mainProgram = "stakpak";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
