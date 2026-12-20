# shamelessly stolen from colin
{
  buildDotnetModule,
  copyDesktopItems,
  dotnetCorePackages,
  emgucv,
  fetchFromGitHub,
  lib,
  makeDesktopItem,
  writeText,
}:
let
  # zip and image formats are left out so UVtools doesn't claim them
  mimeTypes = {
    "anycubic-photons" = [ "photons" ];
    "anycubic-photon-workshop" = [
      "pws"
      "pw0"
      "pwx"
      "dlp"
      "dl2p"
      "pwmx"
      "pmx2"
      "pwmb"
      "px6s"
      "pwmo"
      "pm3n"
      "pm4n"
      "pwms"
      "pwma"
      "pmsq"
      "pm3"
      "pm3m"
      "pm3r"
      "pm5"
      "pm5s"
      "m5sp"
      "pwc"
    ];
    "anycubic-zip" = [
      "pm4u"
      "pm7"
      "pm7m"
      "pwsz"
      "pp1"
      "pp1m"
    ];
    "anet" = [
      "n4"
      "n7"
    ];
    "chitubox" = [
      "photon"
      "cbddlp"
      "ctb"
    ];
    "creality-cxdlp" = [
      "cxdlp"
      "cxdlpv4"
    ];
    "voxelab-fdg" = [ "fdg" ];
    "gr1" = [ "gr1" ];
    "makerbase-mdlp" = [ "mdlp" ];
    "elegoo-goo" = [
      "goo"
      "prz"
    ];
    "prusa-sl1" = [
      "sl1"
      "sl1s"
    ];
    "chitubox-phz" = [ "phz" ];
    "uniformation-jxs" = [ "jxs" ];
    "uvj" = [ "uvj" ];
    "nanodlp" = [ "nanodlp" ];
    "unizmaker-zcode" = [ "zcode" ];
    "vlare-osf" = [
      "osf"
      "vlr"
    ];
    "voxeldance-vdt" = [ "vdt" ];
    "zsuite-zcodex" = [ "zcodex" ];
    "novamaker-cws" = [ "cws" ];
    "longer-lgs" = [
      "lgs"
      "lgs30"
      "lgs120"
      "lgs4k"
    ];
    "osla" = [
      "osla"
      "omsla"
      "odlp"
    ];
    "emake3d-qdt" = [ "qdt" ];
    "flashforge-svgx" = [ "svgx" ];
  };
  mimeName = name: "application/x-uvtools-${name}";
  mimeXml = writeText "uvtools-mime.xml" ''
    <?xml version="1.0" encoding="UTF-8"?>
    <mime-info xmlns="http://www.freedesktop.org/standards/shared-mime-info">
    ${
      lib.concatStrings (
        lib.mapAttrsToList (name: exts: ''
          <mime-type type="${mimeName name}">
            <comment>${name} MSLA print file</comment>
            ${lib.concatMapStrings (e: ''<glob pattern="*.${e}"/>'') exts}
          </mime-type>
        '') mimeTypes
      )
    }</mime-info>
  '';
in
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

  nativeBuildInputs = [ copyDesktopItems ];

  desktopItems = [
    (makeDesktopItem {
      name = "uvtools";
      desktopName = "UVtools";
      comment = finalAttrs.meta.description;
      exec = "UVtools %F";
      icon = "uvtools";
      mimeTypes = map mimeName (lib.attrNames mimeTypes);
      categories = [
        "Graphics"
        "3DGraphics"
        "Engineering"
      ];
    })
  ];

  postInstall = ''
    install -Dm644 UVtools.CAD/UVtools.svg $out/share/icons/hicolor/scalable/apps/uvtools.svg
    install -Dm644 UVtools.CAD/UVtools.png $out/share/icons/hicolor/256x256/apps/uvtools.png
    install -Dm644 ${mimeXml} $out/share/mime/packages/uvtools.xml
  '';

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
