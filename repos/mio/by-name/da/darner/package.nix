{
  lib,
  stdenv,
  makeDesktopItem,
  symlinkJoin,
  zenity,
  coreutils,
  umu-launcher,
  pkgsCross,
  fetchFromGitea,
  nix,
  nix-update,
  writeShellApplication,
}:

let
  mingw = pkgsCross.mingw-msvcrt-x86_64;
  windows = mingw.rustPlatform.buildRustPackage (finalAttrs: {
    pname = "darner";
    version = "2026.12.02.02";

    src = fetchFromGitea {
      domain = "codefloe.com";
      owner = "TrustNo1";
      repo = "Darner";
      tag = "v${finalAttrs.version}";
      hash = "sha256-f3SjvmAYcZPbgnkmtad2e+NLMHiHuY0ME0LxsjpMlNw=";
    };

    cargoHash = "sha256-e2Ftn5tmrBGGnO7mr+uMABkkCFtYCnRuym7fkgfq+Ac=";
    cargoBuildFlags = [
      "-p"
      "darner"
    ];
    # Mimalloc's C thread-local storage pulls in GCC's emutls implementation.
    # Rust passes -nodefaultlibs, so link GCC's MinGW threading runtime explicitly.
    RUSTFLAGS = lib.concatMapStringsSep " " (arg: "-C link-arg=${arg}") [
      "${mingw.windows.mcfgthreads}/lib/libmcfgthread.a"
      "-l:libssp.a"
      "-lntdll"
      "-lkernel32"
      "-ladvapi32"
      "-lmsvcrt"
    ];

    doCheck = false; # The test binaries target Windows.

    passthru.updateScript = writeShellApplication {
      name = "update-darner";
      runtimeInputs = [
        nix
        nix-update
      ];
      text = ''
        nix-update --flake --version-regex '^v([0-9.]+)$' darner
      '';
    };

    meta = {
      description = "Xbox Series X|S emulator for Windows";
      homepage = "https://codefloe.com/TrustNo1/Darner";
      license = lib.licenses.gpl3Plus;
      mainProgram = "darner.exe";
      platforms = [ "x86_64-windows" ];
    };
  });

  desktopItem = makeDesktopItem {
    name = "darner";
    desktopName = "Darner";
    exec = "darner";
    icon = "applications-games";
    categories = [
      "Game"
      "Emulator"
    ];
  };

  launcher = writeShellApplication {
    name = "darner";
    runtimeInputs = [
      coreutils
      umu-launcher
      zenity
    ];
    text = ''
      if [[ "''${1:-}" == --help || "''${1:-}" == -h ]]; then
        echo "Usage: darner [path/to/game_scarlett_master.exe [Darner play options]]"
        exit 0
      fi
      if [[ $# -eq 0 ]]; then
        game=$(zenity --file-selection --title="Darner — Select your game executable" \
          --file-filter="Game executable | game_scarlett_master.exe") || exit 0
        set -- "$game"
      fi
      if [[ ! -f "$1" ]]; then
        printf 'Darner: no game executable at %s\n' "$1" >&2
        exit 1
      fi
      game=$(realpath -- "$1")
      shift

      export GAMEID="''${GAMEID:-umu-default}"
      export PROTONPATH="''${PROTONPATH:-GE-Proton}"
      export STEAM_COMPAT_INSTALL_PATH="''${STEAM_COMPAT_INSTALL_PATH:-$(dirname -- "$game")}"
      export WINEPREFIX="''${WINEPREFIX:-''${XDG_DATA_HOME:-$HOME/.local/share}/darner/prefix}"
      exec umu-run ${windows}/bin/darner.exe play "Z:$game" --dlss off --no-framegen-ready "$@"
    '';
  };

in
if stdenv.hostPlatform.system != "x86_64-linux" then
  windows
else
  symlinkJoin {
    pname = "darner";
    inherit (windows) version;
    paths = [
      windows
      launcher
      desktopItem
    ];
    passthru = {
      inherit (windows) src cargoDeps updateScript;
    };
    meta = windows.meta // {
      mainProgram = "darner";
      platforms = [ "x86_64-linux" ];
    };
  }
