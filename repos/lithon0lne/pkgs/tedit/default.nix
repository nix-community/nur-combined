{
  lib,
  dotnetCorePackages,
  fetchFromGitHub,
  buildDotnetModule,
  xorg,
}:

buildDotnetModule rec {
  pname = "tedit-avalonia";
  version = "5.0.0-beta18";

  src = fetchFromGitHub {
    owner = "TEdit";
    repo = "Terraria-Map-Editor";
    tag = version;
    # hash = "sha256-Xc5imqysi8Y3PqfqQ1h5e0HYNn8Rwp+Dh+jY37qu24g=";
    hash = "sha256-xGwN12N33k10InArbcgbYsczDNfGvGQ6qHj2z4OeH5s=";
  };

  projectFile = "src/TEdit5/TEdit5.csproj";
  nugetDeps = ./deps.json;

  dotnet-sdk = dotnetCorePackages.sdk_9_0;
  dotnet-runtime = dotnetCorePackages.runtime_9_0;

  runtimeDeps = [
    xorg.libX11
  ];

  executables = [ "TEdit5" ];

  meta = {
    broken = true;
    description = "Stand alone, open source map editor for Terraria";
    homepage = "https://github.com/TEdit/Terraria-Map-Editor";
    license = lib.licenses.mspl;
    mainProgram = "TEdit5";
  };
}
