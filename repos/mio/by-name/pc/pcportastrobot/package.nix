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
  nix-update,
  writeShellApplication,
  nix-update-script,
}:

buildDotnetModule rec {
  pname = "pcportastrobot-launcher";
  version = "1.2.39-unstable-2026-12-08";

  src = fetchFromGitHub {
    owner = "imnotsharingmyname";
    repo = "pcportastrobot";
    rev = "0ece09f8b4143cf5310b2faa21e9f4872a86da5e";
    hash = "sha256-BSJ6WCpTx0DrTg44437/EGSSZ3F897j4HM7USgePLYU=";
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

  passthru.updateScript = writeShellApplication {
    name = "update-pcportastrobot";
    runtimeInputs = [ nix-update ];
    text = ''
      export UPDATE_NIX_ATTR_PATH="pcportastrobot"
      exec ${
        lib.escapeShellArgs (nix-update-script {
          extraArgs = [ "--version=branch" ];
        })
      } "$@"
    '';
  };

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
