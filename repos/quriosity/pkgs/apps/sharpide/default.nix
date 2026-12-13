{ lib
, stdenv
, fetchurl
, makeDesktopItem
, makeWrapper
, autoPatchelfHook
, alsa-lib
, dbus
, fontconfig
, freetype
, gtk3
, libGL
, libdrm
, libgbm
, libnotify
, libpulseaudio
, libxkbcommon
, libx11
, libxcursor
, libxext
, libxfixes
, libxi
, libxinerama
, libxrandr
, libxrender
, libxxf86vm
, libxcb
, dotnet-sdk_11
, openssl
, pipewire
, udev
, wayland
}:

let
  pname = "sharpide";
  version = "0.1.36";

  src = fetchurl {
    url = "https://github.com/MattParkerDev/SharpIDE/releases/download/v${version}/sharpide-linux-x64-${version}.tar.gz";
    hash = "sha256-aNHcJIKUfjY+VM6FgvJrD1IC0KpRQtM6qvu81IPbB2o=";
  };

  desktopItem = makeDesktopItem {
    name = pname;
    exec = pname;
    icon = "applications-development";
    desktopName = "SharpIDE";
    comment = "A modern, cross-platform IDE for .NET";
    categories = [ "Development" "IDE" ];
    startupWMClass = "SharpIDE";
  };

  runtimeLibs = [
    alsa-lib
    dbus
    fontconfig
    freetype
    gtk3
    libGL
    libdrm
    libgbm
    libnotify
    libpulseaudio
    libxkbcommon
    libx11
    libxcursor
    libxext
    libxfixes
    libxi
    libxinerama
    libxrandr
    libxrender
    libxxf86vm
    libxcb
    (lib.getOutput "out" openssl)
    pipewire
    stdenv.cc.cc.lib
    udev
    wayland
  ];
in
stdenv.mkDerivation {
  inherit pname version src;
  sourceRoot = ".";

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
  ];

  buildInputs = runtimeLibs;

  # The bundled .NET tracing provider requests an optional, unavailable LTTng SONAME.
  autoPatchelfIgnoreMissingDeps = [ "liblttng-ust.so.0" ];

  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/opt/${pname} $out/bin
    cp -a . $out/opt/${pname}/

    # This release is glibc-only; discard the unused musl debugger shim.
    rm -f $out/opt/${pname}/data_SharpIDE.Godot_linuxbsd_x86_64/SharpDbg/runtimes/linux-musl-x64/native/libdbgshim.so

    makeWrapper $out/opt/${pname}/SharpIDE.x86_64 $out/bin/${pname} \
      --prefix PATH : "${lib.makeBinPath [ dotnet-sdk_11 ]}" \
      --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath runtimeLibs}"

    install -Dm444 ${desktopItem}/share/applications/${pname}.desktop \
      $out/share/applications/${pname}.desktop

    runHook postInstall
  '';

  meta = with lib; {
    description = "A modern, cross-platform IDE for .NET";
    homepage = "https://github.com/MattParkerDev/SharpIDE";
    license = licenses.mit;
    sourceProvenance = [ sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = pname;
  };
}
