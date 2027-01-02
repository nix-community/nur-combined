{
  lib,
  stdenv,
  bash,
  cabextract,
  coreutils,
  curl,
  directx-shader-compiler,
  fetchgit,
  git,
  gnugrep,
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
              coreutils
              gnugrep
              gnused
              git
              nix
              nix-update
              python3
            ];
            text = ''
                            # nix-update cannot list tags for this self-hosted Gitea host, so
                            # resolve the newest stable tag here and pass it explicitly.
                            version=$(
                              git ls-remote --tags --refs https://git.larpcity.xyz/larpcity/larp.git \
                                | sed 's#.*refs/tags/##' \
                                | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' \
                                | sort -V | tail -n 1
                            )
                            pkg="$(git rev-parse --show-toplevel)/by-name/la/larp/package.nix"
                            # The Linux/Proton build is pinned to its own tag; nix-update also
                            # rewrites its cargoHash when it updates the Windows build, so save
                            # and restore that line.
                            proton_cargo=$(grep '^    cargoHash = ' "$pkg" | tail -n 1 | sed -E 's/^    cargoHash = "(.*)";$/\1/')
                            nix-update --flake --url https://git.larpcity.xyz/larpcity/larp --version "''${version#v}" --version-regex '^v([0-9]+\.[0-9]+\.[0-9]+)$' larp.windowsBuild "$@"
                            if [ -n "$proton_cargo" ]; then
                              python3 -c '
              import pathlib, sys
              p = pathlib.Path(sys.argv[1])
              lines = p.read_text().splitlines(keepends=True)
              idx = [i for i, l in enumerate(lines) if l.startswith("    cargoHash = ")]
              if idx:
                  lines[idx[-1]] = f"    cargoHash = \"{sys.argv[2]}\";\n"
                  p.write_text("".join(lines))
              ' "$pkg" "$proton_cargo"
                            fi
            '';
          };
        };

        meta = {
          description = "Xbox Series to Windows D3D12 compatibility layer";
          homepage = "https://git.larpcity.xyz/larpcity/larp";
          license = lib.licenses.gpl3Plus;
          mainProgram = "larp.exe";
          platforms = [ "x86_64-windows" ];
        };
      }
      // pins
    );

  # Upstream's stable Windows source tag.
  windows = buildLarp (rec {
    version = "1.4.3";

    src = fetchgit {
      url = "https://git.larpcity.xyz/larpcity/larp.git";
      tag = "v${version}";
      hash = "sha256-aOew0ZGfIA8aOdrm3gHMbTZddpln1EHAscLSwk45A5s=";
    };

    cargoHash = "sha256-BWfvAcpTj7z91j2tosOVCkVYstcXkzLbZjIbIFHxp0k=";
  });

  protonBuild = buildLarp {
    # Upstream's tagged Linux/Proton source, which carries the Linux scripts
    # used by the launcher below.
    version = "1.3.1-unstable-2026-12-11";

    src = fetchgit {
      url = "https://git.larpcity.xyz/larpcity/larp.git";
      tag = "v1.3.1-linux-rc.4";
      hash = "sha256-UjUzz/HR15C8oAT7YaSr0UFP7ubm6OhhSnN4fZ3u29I=";
    };

    cargoHash = "sha256-oKIfdzevGqZYJByB7OP+KC1jUnK22OvMX7a5jfQD/Ko=";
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
        target = "\n  return 1\n}\n\n# Whether play.log"
        replacement = (
            f'\n  if [[ -f "{proton}/proton" ]]; then\n'
            f"    printf '%s\\n' \"{proton}\"\n"
            '    return 0\n'
            '  fi\n'
            '  return 1\n}\n\n# Whether play.log'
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
