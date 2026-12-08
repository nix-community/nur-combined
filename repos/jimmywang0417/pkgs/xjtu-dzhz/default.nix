{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  dpkg,
  makeWrapper,
  fontconfig,
  jre,
  libglvnd,
  libwebp,
  libx11,
  xdg-utils,
}:
assert lib.assertMsg (lib.versionAtLeast jre.version "21") "xjtu-dzhz requires Java 21 or later";
stdenv.mkDerivation (finalAttrs: {
  pname = "xjtu-dzhz";
  version = "6.2.2";

  src = fetchurl {
    url = "https://github.com/xjtu-dzhz/dzhz/releases/download/v${finalAttrs.version}/xjtu-dzhz_${finalAttrs.version}_amd64.deb";
    hash = "sha256-xY96edXbaE/j9fIPwnZDES8hR0roFrIMdCl1WPt0sX4=";
  };

  nativeBuildInputs = [
    autoPatchelfHook
    dpkg
    libwebp
    makeWrapper
  ];

  buildInputs = [
    fontconfig
    libglvnd
    libx11
    stdenv.cc.cc.lib
  ];

  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;

  unpackPhase = ''
    runHook preUnpack
    dpkg-deb -x "$src" .
    runHook postUnpack
  '';

  installPhase = ''
    runHook preInstall

    upstream=opt/xjtu-dzhz
    app="$out/lib/xjtu-dzhz"
    desktop="$out/share/applications/xjtu-dzhz-xjtu-dzhz.desktop"
    icon="$out/share/icons/hicolor/256x256/apps/xjtu-dzhz.png"

    # jpackage looks for Java at lib/runtime relative to the application directory.
    mkdir -p "$app/lib" "$(dirname "$icon")"
    cp -a "$upstream/bin" "$app/"
    cp -a "$upstream/lib/app" "$upstream/lib/libapplauncher.so" "$app/lib/"
    ln -s "${jre.home}" "$app/lib/runtime"
    test -f "$app/lib/runtime/lib/libjli.so"
    "$app/lib/runtime/bin/java" --describe-module java.desktop >/dev/null
    "$app/lib/runtime/bin/java" --describe-module jdk.httpserver >/dev/null

    # The upstream icon is WebP despite its .png extension.
    dwebp "$upstream/lib/xjtu-dzhz.png" -o "$icon"
    install -Dm644 "$upstream/lib/xjtu-dzhz-xjtu-dzhz.desktop" "$desktop"
    substituteInPlace "$desktop" \
      --replace-fail 'Exec=/opt/xjtu-dzhz/bin/xjtu-dzhz' "Exec=$out/bin/xjtu-dzhz" \
      --replace-fail 'Icon=/opt/xjtu-dzhz/lib/xjtu-dzhz.png' 'Icon=xjtu-dzhz'

    makeWrapper "$app/bin/xjtu-dzhz" "$out/bin/xjtu-dzhz" \
      --prefix PATH : "${lib.makeBinPath [ xdg-utils ]}"

    runHook postInstall
  '';

  meta = {
    description = "Daizong Box desktop toolkit for Xi'an Jiaotong University";
    homepage = "https://github.com/xjtu-dzhz/dzhz";
    changelog = "https://github.com/xjtu-dzhz/dzhz/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.gpl3Only;
    mainProgram = "xjtu-dzhz";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
