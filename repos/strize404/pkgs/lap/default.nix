{
  lib,
  stdenv,
  appimageTools,
  fetchurl,
}:

let
  pname = "lap";
  version = "0.4.2";

  sources = {
    x86_64-linux = {
      arch = "amd64";
      sha256 = "adb1b5c280bbfd119ff13d714a58d9d8302123ca4ac53de20cdd77d26106b860";
    };
    aarch64-linux = {
      arch = "aarch64";
      sha256 = "6fdf068458ed2e45a4467b55ef03544e2de8d2ffcace53842b21563109bce359";
    };
  };

  source =
    sources.${stdenv.hostPlatform.system}
      or (throw "lap: unsupported system ${stdenv.hostPlatform.system}");

  src = fetchurl {
    url = "https://github.com/julyx10/lap/releases/download/v${version}/Lap_${version}_${source.arch}.AppImage";
    inherit (source) sha256;
  };

  contents = appimageTools.extract { inherit pname version src; };
in
appimageTools.wrapType2 {
  inherit pname version src;

  # Lap uses system GStreamer for video playback
  extraPkgs =
    pkgs:
    [
      pkgs.elfutils.out # libelf.so.1
      pkgs.zstd.out # libzstd.so.1
      pkgs.zlib
      pkgs.xz.out
      pkgs.bzip2.out
    ]
    ++ (with pkgs.gst_all_1; [
      gstreamer
      gst-plugins-base
      gst-plugins-good
      gst-plugins-bad
      gst-libav
    ]);

  extraInstallCommands = ''
    for f in ${contents}/*.desktop; do
      install -Dm444 "$f" "$out/share/applications/${pname}.desktop"
    done
    sed -i 's|^Exec=[^ ]*|Exec=${pname}|' "$out/share/applications/${pname}.desktop"

    if [ -d ${contents}/usr/share/icons ]; then
      cp -r ${contents}/usr/share/icons "$out/share/"
    fi
  '';

  meta = {
    description = "Local-first desktop photo manager";
    homepage = "https://github.com/julyx10/lap";
    license = lib.licenses.gpl3Plus;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = builtins.attrNames sources;
    mainProgram = pname;
  };
}
