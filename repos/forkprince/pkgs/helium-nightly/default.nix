{
  stdenvNoCC,
  fetchurl,
  _7zz,
  lib,
  ...
}: let
  ver = lib.helper.read ./version.json;

  pname = "helium";
  src = fetchurl (lib.helper.getPlatform stdenvNoCC.hostPlatform.system ver);

  version = lib.helper.getVersion stdenvNoCC.hostPlatform.system ver;

  meta = {
    description = "Private, fast, and honest web browser (nightly builds)";
    homepage = "https://github.com/imputnet/helium";
    changelog = "https://github.com/imputnet/helium/releases/tag/${version}";
    license = lib.licenses.gpl3;
    maintainers = with lib.maintainers; [Prinky Ev357 LarsArtmann];
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
    mainProgram = "helium";
    sourceProvenance = [lib.sourceTypes.binaryNativeCode];
  };
in
  if stdenvNoCC.hostPlatform.isDarwin
  then
    stdenvNoCC.mkDerivation (lib.helper.mkDarwin {
      inherit pname version src meta;

      nativeBuildInputs = [_7zz];
    })
  else
    lib.helper.mkAppImage {
      inherit pname version src meta;

      desktopName = "Helium";
      categories = ["Network" "WebBrowser"];
      extraDesktopItem = {
        mimeTypes = [
          "application/pdf"
          "application/rdf+xml"
          "application/rss+xml"
          "application/xhtml+xml"
          "application/xhtml_xml"
          "application/xml"
          "image/gif"
          "image/jpeg"
          "image/png"
          "image/webp"
          "text/html"
          "text/xml"
          "x-scheme-handler/http"
          "x-scheme-handler/https"
        ];
      };
    }
