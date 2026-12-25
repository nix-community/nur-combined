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
, libcxx
, llvmPackages
, dotnet-sdk_11
, musl
, openssl
, pipewire
, udev
, wayland
, vulkan-loader
}:

let
  pname = "opendevelop";
  version = "v6.0.0-rc10";

  src = fetchurl {
    url = "https://github.com/lextudio/OpenDevelop/releases/download/${version}/OpenDevelop-linux-x64.tar.xz";
    hash = "sha256-nbljY4DE5UZlgVAcF2qJ4GXKx2QROMm1NTp4e/ERaCY=";
  };

  desktopItem = makeDesktopItem {
    name = pname;
    exec = pname;
    icon = "applications-development";
    desktopName = "OpenDevelop";
    comment = "OpenDevelop is a free IDE for .NET programming languages.";
    categories = [ "Development" "IDE" ];
    startupWMClass = "OpenDevelop";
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
    libcxx
    llvmPackages.libunwind
    (lib.getOutput "out" openssl)
    musl
    pipewire
    stdenv.cc.cc.lib
    udev
    wayland
    vulkan-loader
  ];
in
stdenv.mkDerivation {
  inherit pname version src;

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
  ];

  buildInputs = runtimeLibs;

  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;
  autoPatchelfIgnoreMissingDeps = [ "liblog.so" ];

  installPhase = ''
    runHook preInstall

    mkdir -p $out/opt/${pname} $out/bin
    cp -a . $out/opt/${pname}/

    makeWrapper $out/opt/${pname}/OpenDevelop $out/bin/${pname} \
      --prefix PATH : "${lib.makeBinPath [ dotnet-sdk_11 ]}" \
      --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath runtimeLibs}"

    install -Dm444 ${desktopItem}/share/applications/${pname}.desktop \
      $out/share/applications/${pname}.desktop

    runHook postInstall
  '';

  meta = with lib; {
    description = "OpenDevelop is a free IDE for .NET programming languages.";
    homepage = "https://github.com/lextudio/OpenDevelop";
    license = licenses.mit;
    sourceProvenance = [ sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = pname;
  };
}