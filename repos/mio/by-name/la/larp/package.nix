{
  lib,
  stdenv,
  bash,
  cabextract,
  coreutils,
  curl,
  directx-shader-compiler,
  fetchFromGitHub,
  gnused,
  makeDesktopItem,
  nix,
  nix-update,
  pkgsCross,
  proton-ge-bin,
  python3,
  runCommand,
  symlinkJoin,
  umu-launcher,
  winetricks,
  writeShellApplication,
  zenity,
}:

let
  mingw = pkgsCross.mingw-msvcrt-x86_64;
  buildLarp =
    pins:
    mingw.rustPlatform.buildRustPackage (
      {
        pname = "larp";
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

        passthru = {
          updateScript = writeShellApplication {
            name = "update-larp";
            runtimeInputs = [
              nix
              nix-update
            ];
            text = ''
              nix-update --flake --use-github-releases --version-regex '^v([0-9]+\.[0-9]+\.[0-9]+)$' larp.windowsBuild "$@"
            '';
          };
        };

        meta = {
          description = "Xbox Series to Windows D3D12 compatibility layer";
          homepage = "https://github.com/larpcity/larp";
          license = lib.licenses.gpl3Plus;
          mainProgram = "larp.exe";
          platforms = [ "x86_64-windows" ];
        };
      }
      // pins
    );

  # Upstream ships this release for Windows NVIDIA.
  windows = buildLarp {
    version = "1.2.4";

    src = fetchFromGitHub {
      owner = "larpcity";
      repo = "larp";
      rev = "v1.2.4";
      hash = "sha256-ZTTkhSPAeYG5RxqJ/5nCN34UWtANVnXizdNOvfncwi4=";
    };

    cargoHash = "sha256-oKIfdzevGqZYJByB7OP+KC1jUnK22OvMX7a5jfQD/Ko=";
  };

  protonBuild = buildLarp {
    # Tracks upstream's linux-test branch (used to build the Linux/Proton
    # releases, shipping upstream's linux/{common,setup,run}.sh scripts and
    # Linux/RADV fixes on top of the latest v1.1.6 release).
    version = "1.1.6-unstable-2026-12-05";

    src = fetchFromGitHub {
      owner = "gamingwithhomie";
      repo = "larp";
      rev = "04360294e112eff61a2282864eb5ee8b7a0b044a";
      hash = "sha256-bPTzwl/5yAUOMqXoYfdLzEqNxHk4c0+SP+4/pEVTp6g=";
    };

    cargoHash = "sha256-NH+nF77MaR+ru1trBQvPRyuY5jjm222OpEIKi6p51dg=";
  };

  # Stage upstream's Linux/Proton scripts beside a symlink to the built
  # bin/{larp.exe,shader-replace} so upstream's release-layout lookup in
  # linux/run.sh finds them without rewriting the scripts.
  linuxRuntime =
    runCommand "larp-linux-runtime-${protonBuild.version}"
      {
        nativeBuildInputs = [ python3 ];
      }
      ''
        mkdir -p "$out/share/larp/linux"
        ln -s "${protonBuild}/bin" "$out/share/larp/bin"
        install -m644 "${protonBuild.src}/linux/common.sh" "$out/share/larp/linux/common.sh"
        install -m644 "${protonBuild.src}/linux/config.example.env" "$out/share/larp/linux/config.example.env"
        install -m755 "${protonBuild.src}/linux/run.sh" "$out/share/larp/linux/run.sh"
        install -m755 "${protonBuild.src}/linux/setup.sh" "$out/share/larp/linux/setup.sh"

        # Fall back to nixpkgs' GE-Proton when PROTONPATH is unset and no Steam
        # Proton installation is found, and point winetricks at that Proton's
        # wine/wineserver when no host wine is on PATH.
        python3 - "$out/share/larp/linux/common.sh" "$out/share/larp/linux/setup.sh" "${proton-ge-bin.steamcompattool}" <<'PY'
        import pathlib, sys

        common = pathlib.Path(sys.argv[1])
        setup = pathlib.Path(sys.argv[2])
        proton = sys.argv[3]

        common_text = common.read_text()
        target = '    done < <(compgen -G "$root/compatibilitytools.d/GE-Proton*" 2>/dev/null | sort -r)\n  done\n\n  return 1'
        replacement = (
            '    done < <(compgen -G "$root/compatibilitytools.d/GE-Proton*" 2>/dev/null | sort -r)\n'
            '  done\n\n'
            f'  if [[ -f "{proton}/proton" ]]; then\n'
            f'    printf \'%s\\n\' "{proton}"\n'
            '    return 0\n'
            '  fi\n\n'
            '  return 1'
        )
        assert target in common_text, "expected larp_find_proton tail in common.sh"
        common.write_text(common_text.replace(target, replacement, 1))

        setup_text = setup.read_text()
        wt_target = 'WINEPREFIX="$WINEPREFIX/pfx" winetricks -q d3dcompiler_47'
        wt_replacement = (
            'WINE="''${WINE:-$PROTON_DIR/files/bin/wine}" '
            'WINESERVER="''${WINESERVER:-$PROTON_DIR/files/bin/wineserver}" '
            'WINEPREFIX="$WINEPREFIX/pfx" winetricks -q d3dcompiler_47'
        )
        assert wt_target in setup_text, "expected winetricks invocation in setup.sh"
        setup.write_text(setup_text.replace(wt_target, wt_replacement, 1))
        PY
      '';

  linuxRuntimeInputs = [
    bash
    cabextract
    coreutils
    curl
    gnused
    umu-launcher
    winetricks
  ];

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
    runtimeInputs = linuxRuntimeInputs ++ [ zenity ];
    text = ''
      export LARP_NO_NIX_AUTO=1

      # When launched with no arguments (e.g. from the desktop entry) and no
      # LARP_GAME_EXE configured in env or linux.env, prompt via zenity.
      if [[ $# -eq 0 && -z "''${LARP_GAME_EXE:-}" ]]; then
        cfg="''${LARP_LINUX_CONFIG:-''${XDG_CONFIG_HOME:-$HOME/.config}/larp/linux.env}"
        has_cfg_game=0
        if [[ -f "$cfg" && "$cfg" != "/dev/null" ]]; then
          if (
            # shellcheck source=/dev/null
            source "$cfg"
            [[ -n "''${LARP_GAME_EXE:-}" ]]
          ); then
            has_cfg_game=1
          fi
        fi
        if [[ "$has_cfg_game" -eq 0 ]]; then
          game=$(zenity --file-selection --title="Larp — Select your game executable" \
            --file-filter="Game executable | game_scarlett_master.exe") || exit 0
          set -- "$game"
        fi
      fi

      exec bash "${linuxRuntime}/share/larp/linux/run.sh" "$@"
    '';
  };

  setupLauncher = writeShellApplication {
    name = "larp-setup";
    runtimeInputs = linuxRuntimeInputs;
    text = ''
      export LARP_NO_NIX_AUTO=1
      exec bash "${linuxRuntime}/share/larp/linux/setup.sh" "$@"
    '';
  };
in
if stdenv.hostPlatform.system != "x86_64-linux" then
  windows
else
  symlinkJoin {
    pname = "larp";
    inherit (protonBuild) version;
    paths = [
      protonBuild
      linuxRuntime
      launcher
      setupLauncher
      desktopItem
    ];
    passthru = {
      inherit (protonBuild) src cargoDeps updateScript;
      windowsBuild = windows;
    };
    meta = windows.meta // {
      mainProgram = "larp";
      platforms = [ "x86_64-linux" ];
    };
  }
