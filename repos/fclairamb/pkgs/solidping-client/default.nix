{
  lib,
  stdenvNoCC,
  fetchurl,
  gzip,
}:

let
  # Shared with solidping; bump both with ../solidping/update.sh.
  sources = lib.importJSON ../solidping/sources.json;
  inherit (sources) version;
  system = stdenvNoCC.hostPlatform.system;
  platform = sources.platforms.${system} or (throw "solidping-client: unsupported system ${system}");
in
stdenvNoCC.mkDerivation {
  pname = "solidping-client";
  inherit version;

  src = fetchurl {
    url = "https://github.com/fclairamb/solidping/releases/download/v${version}/sp-${platform}.gz";
    hash = sources.hashes.sp.${system};
  };

  nativeBuildInputs = [ gzip ];

  dontUnpack = true;
  dontConfigure = true;
  dontBuild = true;
  # Prebuilt, statically linked Go binary.
  dontStrip = true;
  dontPatchELF = true;

  installPhase = ''
    runHook preInstall
    mkdir -p $out/bin
    gzip -dc $src > $out/bin/sp
    chmod 755 $out/bin/sp
    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    $out/bin/sp --version > version.txt
    grep "sp version ${version}" version.txt
    runHook postInstallCheck
  '';

  meta = {
    description = "SolidPing CLI (sp): manage and monitor SolidPing instances";
    homepage = "https://solidping.io";
    downloadPage = "https://github.com/fclairamb/solidping/releases";
    changelog = "https://github.com/fclairamb/solidping/releases/tag/v${version}";
    license = lib.licenses.agpl3Only;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = builtins.attrNames sources.hashes.sp;
    mainProgram = "sp";
  };
}
