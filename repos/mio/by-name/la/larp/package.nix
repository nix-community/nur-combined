{
  lib,
  stdenv,
  makeDesktopItem,
  symlinkJoin,
  zenity,
  coreutils,
  directx-shader-compiler,
  umu-launcher,
  pkgsCross,
  fetchFromGitHub,
  nix,
  nix-update,
  writeShellApplication,
}:

let
  mingw = pkgsCross.mingw-msvcrt-x86_64;
  windows = mingw.rustPlatform.buildRustPackage (finalAttrs: {
    pname = "larp";
    version = "1.1.6";

    src = fetchFromGitHub {
      owner = "gamingwithhomie";
      repo = "larp";
      tag = "v${finalAttrs.version}";
      hash = "sha256-tVQemIV87sYMKP72I3zH9HH+o+vUHhEPHTH1cjSZ7AA=";
    };

    cargoHash = "sha256-NH+nF77MaR+ru1trBQvPRyuY5jjm222OpEIKi6p51dg=";

    nativeBuildInputs = [
      directx-shader-compiler
    ];

    cargoBuildFlags = [
      "-p"
      "larp"
    ];

    # D3D12MemAlloc.cpp uses C++17 std::mutex (backed by GCC's mcfgthread) and
    # IID_IUnknown. Link libstdc++ and MinGW's threading runtime statically so
    # larp.exe depends only on standard Windows system DLLs.
    CXXSTDLIB_STATIC = "1";
    RUSTFLAGS = lib.concatMapStringsSep " " (arg: "-C link-arg=${arg}") [
      "${mingw.windows.mcfgthreads}/lib/libmcfgthread.a"
      "-l:libssp.a"
      "-luuid"
      "-lntdll"
      "-lkernel32"
      "-ladvapi32"
      "-lmsvcrt"
    ];

    doCheck = false; # The test binaries target Windows.

    postInstall = ''
      cp -r target/shader-replace "$out/bin/shader-replace"
    '';

    passthru.updateScript = writeShellApplication {
      name = "update-larp";
      runtimeInputs = [
        nix
        nix-update
      ];
      text = ''
        nix-update --flake --version-regex '^v([0-9.]+)$' larp
      '';
    };

    meta = {
      description = "Xbox Series to Windows D3D12 compatibility layer";
      homepage = "https://github.com/gamingwithhomie/larp";
      license = lib.licenses.gpl3Plus;
      mainProgram = "larp.exe";
      platforms = [ "x86_64-windows" ];
    };
  });

  desktopItem = makeDesktopItem {
    name = "larp";
    desktopName = "Larp";
    exec = "larp";
    icon = "applications-games";
    categories = [
      "Game"
      "Emulator"
    ];
  };

  launcher = writeShellApplication {
    name = "larp";
    runtimeInputs = [
      coreutils
      umu-launcher
      zenity
    ];
    text = ''
      if [[ "''${1:-}" == --help || "''${1:-}" == -h ]]; then
        echo "Usage: larp [path/to/game_scarlett_master.exe [larp run options]]"
        exit 0
      fi
      if [[ $# -eq 0 ]]; then
        game=$(zenity --file-selection --title="Larp — Select your game executable" \
          --file-filter="Game executable | game_scarlett_master.exe") || exit 0
        set -- "$game"
      fi
      if [[ ! -f "$1" ]]; then
        printf 'Larp: no game executable at %s\n' "$1" >&2
        exit 1
      fi
      game=$(realpath -- "$1")
      shift

      data_home="''${XDG_DATA_HOME:-$HOME/.local/share}/larp"
      cache_home="''${XDG_CACHE_HOME:-$HOME/.cache}/larp"
      mkdir -p "$data_home/data" "$cache_home"

      # Avoid multi-gigabyte core dumps if the title crashes.
      ulimit -c 0

      export GAMEID="''${GAMEID:-umu-default}"
      export PROTONPATH="''${PROTONPATH:-GE-Proton}"
      export STEAM_COMPAT_INSTALL_PATH="''${STEAM_COMPAT_INSTALL_PATH:-$(dirname -- "$game")}"
      export WINEPREFIX="''${WINEPREFIX:-$data_home/prefix}"
      export VKD3D_CONFIG="''${VKD3D_CONFIG:-pipeline_library_app_cache}"
      export LARP_DATA_DIR="''${LARP_DATA_DIR:-Z:$data_home/data}"
      export LARP_CACHE_DIR="''${LARP_CACHE_DIR:-Z:$cache_home}"
      export LARP_SHADER_REPLACE="''${LARP_SHADER_REPLACE:-Z:${windows}/bin/shader-replace}"
      exec umu-run ${windows}/bin/larp.exe run "Z:$game" --execute "$@"
    '';
  };
in
if stdenv.hostPlatform.system != "x86_64-linux" then
  windows
else
  symlinkJoin {
    pname = "larp";
    inherit (windows) version;
    paths = [
      windows
      launcher
      desktopItem
    ];
    passthru = {
      inherit (windows) src cargoDeps updateScript;
      windowsBuild = windows;
    };
    meta = windows.meta // {
      mainProgram = "larp";
      platforms = [ "x86_64-linux" ];
    };
  }
