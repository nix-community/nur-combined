{
  sources,
  lib,
  runCommand,
  qt6,
}:
let
  metadata = lib.importJSON sources.extract."metadata.json";
in
runCommand "${sources.pname}-${metadata.KPlugin.Version}"
  {
    inherit (sources) src;

    passthru.id = metadata.KPlugin.Id;

    meta = {
      description = "Taskbar lyrics plasmoid widget for SPlayer";
      homepage = "https://github.com/lrst6963/Splayer-kde-bar-lyc";
      maintainers = with lib.maintainers; [ ccicnce113424 ];
      license = lib.licenses.gpl3Only;
    };
  }
  ''
    outputdir=$out/share/plasma/plasmoids/${metadata.KPlugin.Id}
    mkdir -p "$outputdir/contents"
    cp -r "$src/contents/." "$outputdir/contents/"
    cp "$src/metadata.json" "$outputdir/metadata.json"

    substituteInPlace "$outputdir/contents/ui/main.qml" \
      --replace-fail "import QtWebSockets 1.0" "import \"file:${qt6.qtwebsockets}/lib/qt-6/qml/QtWebSockets\""
  ''
