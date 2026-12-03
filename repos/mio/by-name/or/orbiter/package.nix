{
  lib,
  stdenv,
  pkgs,
  pkgsCross,
  wineWow64Packages,
  gcenx-wine-staging,
  writeShellApplication,
  msvc-wine-toolchain,
}:

let
  isDarwin = stdenv.hostPlatform.isDarwin;
  wine = if isDarwin then gcenx-wine-staging else wineWow64Packages.full;
  myLib = import ../../../lib { inherit pkgs; };
  inherit (myLib) mkWindowsAppNoCC;
  acceptedMsvcToolchain = msvc-wine-toolchain.override {
    config = pkgs.config // {
      microsoftVisualStudioLicenseAccepted = true;
    };
  };
  orbiterWindows = pkgs.callPackage ./windows.nix {
    inherit wine;
    msvc-wine-toolchain = acceptedMsvcToolchain;
  };
  pname = "orbiter";
  version = orbiterWindows.version;
  winAppDir = "drive_c/Program Files/Orbiter";
  winAppExe = "$WINEPREFIX/${winAppDir}/Orbiter.exe";

  meta = with lib; {
    mainProgram = pname;
    homepage = "https://github.com/orbitersim/orbiter";
    description = "Open-source space flight simulator (MSVC-built under Wine)";
    longDescription = ''
      Builds Orbiter from source with Microsoft's Visual Studio tools under
      Wine. The D3D9 graphics client is included using the June 2010 DirectX
      SDK.
    '';
    license = licenses.mit;
    platforms = [
      "x86_64-linux"
      "aarch64-darwin"
      "x86_64-darwin"
    ];
  };

  installPayload = ''
    mkdir -p "$WINEPREFIX/${winAppDir}"
    cp -a ${orbiterWindows}/Orbiter/. "$WINEPREFIX/${winAppDir}/"
    chmod -R u+rwX "$WINEPREFIX/${winAppDir}"
  '';

  winAppRun = ''$WINE "${winAppExe}" "''${ARGS[@]}"'';

  linux = mkWindowsAppNoCC {
    inherit
      wine
      pname
      version
      meta
      winAppRun
      ;
    src = orbiterWindows;
    dontUnpack = true;
    wineArch = "win64";
    enableMonoBootPrompt = false;
    passthru.windowsBuild = orbiterWindows;
    winAppInstall = installPayload;
    installPhase = ''
      runHook preInstall
      mv "$out/bin/.launcher" "$out/bin/${pname}"
      runHook postInstall
    '';
  };

  darwin = writeShellApplication {
    name = pname;
    runtimeInputs = [ wine ];
    inherit meta;
    passthru.windowsBuild = orbiterWindows;
    text = ''
      set -euo pipefail
      export WINEARCH=win64
      export WINEPREFIX="''${ORBITER_WINEPREFIX:-''${XDG_DATA_HOME:-$HOME/.local/share}/${pname}/wineprefix}"
      WINE="${wine}/bin/wine64"
      if [ ! -e "$WINE" ]; then WINE="${wine}/bin/wine"; fi
      if [ ! -d "$WINEPREFIX" ]; then
        mkdir -p "$WINEPREFIX"
        "$WINE" boot --init || true
        wineserver -w || true
        ${installPayload}
      fi
      cd "$WINEPREFIX/${winAppDir}"
      ARGS=( "$@" )
      exec ${winAppRun}
    '';
  };
in
if isDarwin then darwin else linux
