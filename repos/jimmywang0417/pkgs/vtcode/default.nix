{ lib, stdenvNoCC, fetchurl }:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "vtcode";
  version = "0.191.1";
  src = fetchurl {
    url = "https://github.com/vinhnx/VTCode/releases/download/${finalAttrs.version}/vtcode-${finalAttrs.version}-x86_64-unknown-linux-musl.tar.gz";
    hash = "sha256-M9MTX7LGJVx4QnGKTyZ5jgcmkQ4eHjjUnr3lVnW2xuw=";
  };

  # The release tarball only ships the static CLI and manuals.
  sourceHash = "sha256-MiXNr/wwGvNCOrmKnwpOhXpMxQRrG6lH4/PW7ILw8uc=";
  notices = fetchurl {
    name = "source-${finalAttrs.version}.tar.gz";
    url = "https://codeload.github.com/vinhnx/VTCode/tar.gz/refs/tags/${finalAttrs.version}";
    hash = finalAttrs.sourceHash;
  };

  sourceRoot = ".";
  dontBuild = true;
  installPhase = ''
    runHook preInstall
    install -Dm755 vtcode "$out/bin/vtcode"
    install -Dm644 man/man1/*.1 -t "$out/share/man/man1"
    mkdir -p "$out/share/licenses/vtcode"
    tar -xzf "$notices" --strip-components=1 -C "$out/share/licenses/vtcode" \
      "VTCode-$version/"{LICENSE,LICENSE-MIT,THIRD-PARTY-NOTICES}
    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    export HOME="$TMPDIR/home" XDG_CONFIG_HOME="$TMPDIR/config"
    mkdir -p "$HOME"
    "$out/bin/vtcode" --version > version.txt
    grep -F "vtcode-core $version" version.txt
    "$out/bin/vtcode" acp --help > acp.txt
    grep -F 'vtcode acp' acp.txt
    runHook postInstallCheck
  '';

  meta = {
    description = "Rust coding assistant with an ACP bridge for editors";
    homepage = "https://github.com/vinhnx/VTCode";
    license = with lib.licenses; [ mit asl20 ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "vtcode";
    platforms = [ "x86_64-linux" ];
  };
})
