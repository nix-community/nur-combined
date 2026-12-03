{
  lib,
  stdenv,
  buildDotnetModule,
  dotnetCorePackages,
  fetchFromGitHub,
  makeWrapper,
  desktopToDarwinBundle,
  makeDesktopItem,
  copyDesktopItems,
}:

buildDotnetModule rec {
  pname = "pcportastrobot-launcher";
  version = "1.2.33.0";

  src = fetchFromGitHub {
    owner = "imnotsharingmyname";
    repo = "pcportastrobot";
    rev = "aea611db3bab1c52f15cef29f432860979b4bdd1";
    hash = "sha256-LZ6L6QK9SSX6qDt+YQFWaS4D8+e+eLcUIiaQ9vKIZPo=";
  };

  projectFile = "AstroHybrid.App.Avalonia/AstroHybrid.App.Avalonia.csproj";
  patches = [ ./macos-launcher.patch ];
  dotnet-sdk = dotnetCorePackages.sdk_8_0;
  dotnet-runtime = dotnetCorePackages.runtime_8_0;
  nugetDeps = ./deps.json;
  executables = [ ];
  nativeBuildInputs = [
    makeWrapper
    copyDesktopItems
    desktopToDarwinBundle
  ];

  postInstall = ''
    mkdir -p $out/share/pcportastrobot/Tools
    cp -r ${src}/Tools/linux $out/share/pcportastrobot/Tools/
    cp -r ${src}/Source $out/share/pcportastrobot/
    install -Dm644 ${src}/AstroHybrid.App.Avalonia/Assets/astrohybrid.png \
      $out/share/icons/hicolor/256x256/apps/pcportastrobot.png
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "pcportastrobot";
      desktopName = "AstroHybrid";
      exec = "AstroHybrid";
      icon = "pcportastrobot";
      categories = [ "Game" ];
    })
  ];

  postFixup = ''
    makeWrapper ${dotnetCorePackages.runtime_8_0}/bin/dotnet $out/bin/AstroHybrid \
      --add-flags "$out/lib/$pname/AstroHybrid.dll" \
      --set ASTROHYBRID_PACKAGE_ROOT "$out/share/pcportastrobot"
  '';

  meta = {
    description = "Astro Bot native PC port launcher (launcher build only)";
    homepage = "https://github.com/imnotsharingmyname/pcportastrobot";
    license = lib.licenses.gpl2Only;
    platforms = lib.platforms.darwin;
    mainProgram = "AstroHybrid";
  };
}
