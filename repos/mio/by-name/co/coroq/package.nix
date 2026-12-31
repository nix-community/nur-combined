{
  lib,
  stdenv,
  pkgs,
  fetchgit,
  fetchurl,
  unzip,
  runCommand,
  symlinkJoin,
  pkgsCross,
  directx-shader-compiler,
  proton-ge-bin,
  wineWow64Packages,
  writeShellApplication,
  git,
  nix,
  python3,
  nixfmt-rfc-style,
  ...
}:

let
  version = "1.6.0";
  commit = "a56ff04287543e6ebbb33e6d97b7599303f2582c";
  isLinux = stdenv.hostPlatform.isLinux;

  src = fetchgit {
    url = "https://oak.radicle.garden/rad:z4UZCHMaBaq3yLXwHoG1q5DXVQL5U.git";
    rev = commit;
    hash = "sha256-b/Uziot0ps82YzNF9udxdT8VrXVv6ONtWHaWAywBTQ4=";
  };

  mingw = pkgsCross.mingw-msvcrt-x86_64;

  myLib = import ../../../lib { inherit pkgs; };
  inherit (myLib) mkWindowsAppNoCC;
  wine = wineWow64Packages.full;

  windowsEngine = mingw.rustPlatform.buildRustPackage {
    pname = "coroq-windows";
    inherit version src;

    cargoRoot = "engine";
    buildAndTestSubdir = "engine";
    cargoLock.lockFile = "${src}/engine/Cargo.lock";

    patches = [ ./mingw.patch ];

    cargoBuildFlags = [
      "-p"
      "coroq-engine"
      "--bin"
      "coroq-engine"
      "--bin"
      "coroq-watch"
    ];

    nativeBuildInputs = [ directx-shader-compiler ];

    # coroq-gpu has two separate C++ cc::Build scripts; CXXSTDLIB_STATIC would
    # make both emit the same static:-bundle=stdc++ link and rustc rejects
    # duplicate libraries with modifiers. Link the C++ runtime statically with
    # the MinGW driver flag instead.
    RUSTFLAGS = lib.concatMapStringsSep " " (arg: "-C link-arg=${arg}") [
      "-static-libstdc++"
      "${mingw.windows.mcfgthreads}/lib/libmcfgthread.a"
      "-l:libssp.a"
      "-luuid"
      "-lntdll"
      "-lkernel32"
      "-ladvapi32"
      "-lmsvcrt"
    ];

    env = {
      COROQ_COMMIT = lib.substring 0 12 commit;
      DXC = "${directx-shader-compiler}/bin/dxc";
      # nixpkgs' cargo setup hook asks aws-lc-sys to use a system AWS-LC, which
      # does not exist for the MinGW cross target; build the vendored one.
      AWS_LC_SYS_USE_SYSTEM = "0";
    };

    # The cargo setup hook exports AWS_LC_SYS_USE_SYSTEM=1 after env is set.
    preBuild = ''
      export AWS_LC_SYS_USE_SYSTEM=0
    '';

    doCheck = false;

    meta = {
      description = "Coroq Windows console compatibility runtime, built from source";
      homepage = "https://radicle.network/nodes/oak.radicle.garden/rad%3Az4UZCHMaBaq3yLXwHoG1q5DXVQL5U";
      license = lib.licenses.gpl3Plus;
      mainProgram = "coroq-engine.exe";
      platforms = [ "x86_64-windows" ];
    };
  };

  # The launcher, desktop app and runtime assets come from the vendor's
  # portable release; the engine binaries are replaced with our source build.
  # Upstream's launcher is C#/.NET Framework WPF and needs Windows-only tools
  # (rc.exe, fxc.exe, csc.exe), so it cannot be cross-built on Linux.
  coroqRelease = fetchurl {
    url = "https://git.gtahub.st/InternalEXE/coroq/releases/download/v${version}/Coroq-${version}-windows-x64.zip";
    hash = "sha256-77E+etshErhk9NagVkT2TOr0MZ5K214dEVqPnh7E+5w=";
  };

  windowsRuntime =
    runCommand "coroq-windows-runtime-${version}"
      {
        nativeBuildInputs = [ unzip ];
      }
      ''
        mkdir -p "$out/share/coroq"
        unzip -q ${coroqRelease} -d "$out/share/coroq"
        chmod -R u+w "$out/share/coroq"
        install -m755 ${windowsEngine}/bin/coroq-engine.exe "$out/share/coroq/native/coroq-engine.exe"
        install -m755 ${windowsEngine}/bin/coroq-watch.exe "$out/share/coroq/native/coroq-watch.exe"
      '';

  # Proton's Direct3D translation DLLs, the same ones the longroad package stages.
  protonD3d = pkgs.runCommand "proton-d3d-dlls-${proton-ge-bin.version}" { } ''
    mkdir -p $out/lib/wine
    cp -r ${proton-ge-bin.src}/files/lib/wine/vkd3d-proton $out/lib/wine/
    cp -r ${proton-ge-bin.src}/files/lib/wine/dxvk $out/lib/wine/
    chmod -R u+w $out
  '';

  updateScript = writeShellApplication {
    name = "update-coroq";
    runtimeInputs = [
      git
      nix
      python3
      nixfmt-rfc-style
    ];
    text = ''
      exec ${./update.sh} "$@"
    '';
  };

  linux = mkWindowsAppNoCC {
    pname = "coroq";
    inherit version;
    inherit wine;
    wineArch = "win64";
    enableMonoBootPrompt = false;
    src = windowsRuntime;
    dontUnpack = true;
    passthru = {
      windowsBuild = windowsEngine;
      inherit src updateScript;
    };
    meta = {
      description = "Coroq Linux runtime (source-built Windows engine and vendor launcher under Wine)";
      longDescription = ''
        Runs the Coroq Windows package through Wine with Proton's vkd3d-proton
        and DXVK DLLs. The engine binaries are built from source; the launcher
        and desktop app are the vendor's portable release because the C#/.NET
        Framework WPF launcher cannot be built on Linux. The WPF desktop window
        needs .NET Framework, so the command line (`coroq-cli`) is the usable
        entry point under Wine; `coroq` with no arguments starts Coroq.exe.
      '';
      homepage = "https://radicle.network/nodes/oak.radicle.garden/rad%3Az4UZCHMaBaq3yLXwHoG1q5DXVQL5U";
      license = lib.licenses.gpl3Plus;
      mainProgram = "coroq";
      platforms = [ "x86_64-linux" ];
    };
    winAppInstall = ''
      mkdir -p "$WINEPREFIX/drive_c/Program Files/Coroq"
      cp -a ${windowsRuntime}/share/coroq/. "$WINEPREFIX/drive_c/Program Files/Coroq/"
      sys32="$WINEPREFIX/drive_c/windows/system32"
      for dll in d3d12 d3d12core; do
        install -m644 "${protonD3d}/lib/wine/vkd3d-proton/x86_64-windows/$dll.dll" "$sys32/$dll.dll"
      done
      for dll in dxgi d3d11 d3d10core; do
        install -m644 "${protonD3d}/lib/wine/dxvk/x86_64-windows/$dll.dll" "$sys32/$dll.dll"
      done
    '';
    winAppRun = ''
      ulimit -c 0
      export WINEDLLOVERRIDES="d3d12,d3d12core,dxgi,d3d11,d3d10core=n,b;''${WINEDLLOVERRIDES:-}"
      export WINEDEBUG="''${WINEDEBUG:--all}"
      export WINEFSYNC="''${WINEFSYNC:-1}"
      export GLIBC_TUNABLES="''${GLIBC_TUNABLES:-glibc.pthread.rseq=0}"
      export MESA_SHADER_CACHE_DIR="''${MESA_SHADER_CACHE_DIR:-$HOME/.cache/coroq/mesa-cache}"
      export VKD3D_SHADER_CACHE_PATH="''${VKD3D_SHADER_CACHE_PATH:-$HOME/.cache/coroq/vkd3d-cache}"
      export DXVK_STATE_CACHE_PATH="''${DXVK_STATE_CACHE_PATH:-$HOME/.cache/coroq/dxvk-cache}"
      mkdir -p "$MESA_SHADER_CACHE_DIR" "$VKD3D_SHADER_CACHE_PATH" "$DXVK_STATE_CACHE_PATH"
      appdir="$WINEPREFIX/drive_c/Program Files/Coroq"
      cd "$appdir"
      if [[ -n "''${COROQ_CLI:-}" || ''${#ARGS[@]} -gt 0 ]]; then
        exec "$WINE" "$appdir/coroq-cli.exe" "''${ARGS[@]}"
      fi
      exec "$WINE" "$appdir/Coroq.exe"
    '';
    installPhase = ''
      runHook preInstall
      mv "$out/bin/.launcher" "$out/bin/coroq"
      runHook postInstall
    '';
  };

  coroqCli = writeShellApplication {
    name = "coroq-cli";
    text = ''
      exec env COROQ_CLI=1 ${linux}/bin/coroq "$@"
    '';
  };
in
if isLinux then
  symlinkJoin {
    pname = "coroq";
    inherit version;
    paths = [
      linux
      coroqCli
    ];
    passthru = {
      inherit windowsEngine windowsRuntime updateScript;
      windowsBuild = windowsEngine;
      inherit src;
    };
    meta = linux.meta // {
      mainProgram = "coroq";
    };
  }
else
  windowsEngine
