{
  lib,
  stdenv,
  stdenvNoCC,
  fetchurl,
  patchelf,
  makeWrapper,
  makeDesktopItem,
  copyDesktopItems,
  xdg-utils,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "thyra";
  version = "0.12.0";

  src = fetchurl {
    url = "https://github.com/Yubo-Cao/thyra/releases/download/v${finalAttrs.version}/thyra-linux-x64.tar.xz";
    hash = "sha256-GBd/BDj7rMa5ZjlAJiSEO3KVV4DFRb4gT4T6i+aT98E=";
  };
  # The bundled web app includes fonts and icons under their original licenses.
  sourceHash = "sha256-dkm9lggdOy1RQ8PNl8Num0NBbMp4pLkDkwzTXVGGd60=";
  resources = fetchurl {
    url = "https://codeload.github.com/Yubo-Cao/thyra/tar.gz/refs/tags/v${finalAttrs.version}";
    hash = finalAttrs.sourceHash;
  };

  dontConfigure = true;
  dontBuild = true;
  # The Bun executable only links glibc. Preserve the embedded PWA.
  dontStrip = true;
  dontPatchELF = true;
  nativeBuildInputs = [
    patchelf
    makeWrapper
    copyDesktopItems
  ];

  desktopItems = [
    (makeDesktopItem {
      name = "thyra";
      desktopName = "Thyra";
      comment = "Open the local Herdr web client";
      exec = "thyra --host 127.0.0.1 --open";
      icon = "thyra";
      terminal = true;
      categories = [ "Development" ];
    })
  ];

  installPhase = ''
    runHook preInstall

    install -Dm755 thyra "$out/bin/thyra"
    patchelf --set-interpreter "${stdenv.cc.bintools.dynamicLinker}" "$out/bin/thyra"
    wrapProgram "$out/bin/thyra" \
      --set THYRA_DISABLE_UPDATE_CHECK 1 \
      --suffix PATH : "${lib.makeBinPath [ xdg-utils ]}"

    tar -xzf "$resources" --strip-components=1 \
      "thyra-$version/LICENSE" "thyra-$version/LICENSES" \
      "thyra-$version/THIRD_PARTY_NOTICES.md" "thyra-$version/web/public/thyra-icon.svg"
    install -Dm644 -t "$out/share/licenses/thyra" LICENSE THIRD_PARTY_NOTICES.md
    cp -r LICENSES "$out/share/licenses/thyra/"
    install -Dm644 web/public/thyra-icon.svg "$out/share/icons/hicolor/scalable/apps/thyra.svg"

    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    export HOME="$TMPDIR/home" XDG_CONFIG_HOME="$TMPDIR/config" XDG_CACHE_HOME="$TMPDIR/cache"
    mkdir -p "$HOME"
    "$out/bin/thyra" --version | grep -Fx "thyra $version"
    "$out/bin/thyra" --help >help
    grep -Fq -- '--host' help
    test -s "$out/share/icons/hicolor/scalable/apps/thyra.svg"
    test -s "$out/share/applications/thyra.desktop"
    test -s "$out/share/licenses/thyra/LICENSES/MAPLE-MONO.txt"
    runHook postInstallCheck
  '';

  meta = {
    description = "Browser and mobile PWA client for a separately managed Herdr server";
    homepage = "https://github.com/Yubo-Cao/thyra";
    license = with lib.licenses; [ mit ofl bsd3 cc-by-40 ];
    mainProgram = "thyra";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
