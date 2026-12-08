# shamelessly stolen from colin
{
  buildDotnetModule,
  dotnetCorePackages,
  emgucv,
  fetchFromGitHub,
  lib,
}:
buildDotnetModule (finalAttrs: {
  pname = "UVtools";
  version = "7.2.0";
  src = fetchFromGitHub {
    owner = "sn4k3";
    repo = "UVtools";
    rev = "v${finalAttrs.version}";
    hash = "sha256-de6WDdJvKoqgJ5h+lFgoOQ+VgydBoSq8KAZlqcImUVs=";
  };

  postPatch = ''
    rm global.json
    substituteInPlace UVtools.AvaloniaControls/UVtools.AvaloniaControls.csproj \
      --replace-fail '<TargetFrameworks>net8.0;net9.0;net10.0;net11.0</TargetFrameworks>' '<TargetFrameworks>net11.0</TargetFrameworks>'
  '';

  nugetDeps = ./deps.json;

  dotnet-sdk = dotnetCorePackages.sdk_11_0;
  dotnet-runtime = dotnetCorePackages.runtime_11_0;

  runtimeDeps = [ emgucv ];

  # available projects:
  # - UVtools.Installer/UVtools.Installer.wixproj  (needs WixToolset, not in nixpkgs)
  # - UVtools.Core/UVtools.Core.csproj
  # - UVtools.UI/UVtools.UI.csproj
  # - Scripts/UVtools.ScriptSample/UVtools.ScriptSample.csproj
  # - UVtools.AvaloniaControls/UVtools.AvaloniaControls.csproj
  # - UVtools.Cmd/UVtools.Cmd.csproj
  # TODO: install the UI, and maybe AvaloniaControls too
  # projectFile = "UVtools.Cmd/UVtools.Cmd.csproj";
  projectFile = "UVtools.UI/UVtools.UI.csproj";

  meta = {
    description = "MSLA/DLP, file analysis, calibration, repair, conversion and manipulation";
    maintainers = with lib.maintainers; [ shelvacu ];
  };
})
