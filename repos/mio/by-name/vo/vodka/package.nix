{
  lib,
  stdenv,
  fetchFromGitHub,
  pkgsCross,
  directx-shader-compiler,
  runCommand,
  symlinkJoin,
  makeWrapper,
  python3,
  bash,
  coreutils,
  curl,
  cabextract,
  gnused,
  git,
  nix-update,
  umu-launcher,
  winetricks,
  zenity,
  writeShellApplication,
  makeDesktopItem,
  ...
}:

let
  rev = "e71f45ab581e2a6e4562e3dd4413ee72a29add5b";
  buildStamp = "20261222045301";
  version = "0.9.0";
  mingw = pkgsCross.mingw-msvcrt-x86_64;

  src = fetchFromGitHub {
    owner = "skuza-oss";
    repo = "vodka";
    rev = "v${version}";
    hash = "sha256-evFoLsNCdO1joh1R5ZhCrKk+cQpZ7oMpjFy813g2Tos=";
  };

  windowsBuild = mingw.rustPlatform.buildRustPackage {
    pname = "vodka-windows";
    inherit version src;

    cargoLock = {
      lockFile = "${src}/Cargo.lock";
    };

    cargoBuildFlags = [
      "-p"
      "larp"
    ];

    nativeBuildInputs = [ directx-shader-compiler ];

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

    env = {
      VODKA_BUILD_ID = "${builtins.substring 0 12 rev}-${buildStamp}";
      VODKA_SOURCE_COMMIT = rev;
      DXC = "${directx-shader-compiler}/bin/dxc";
    };

    doCheck = false;

    postInstall = ''
      if [ -d target/shader-replace ]; then
        mkdir -p "$out/bin/shader-replace"
        cp -r target/shader-replace/* "$out/bin/shader-replace/"
      fi
    '';

    meta = {
      description = "VODKA Windows runtime built from source";
      homepage = "https://github.com/skuza-oss/vodka";
      license = lib.licenses.gpl3Plus;
      mainProgram = "vodka.exe";
      platforms = [ "x86_64-windows" ];
    };
  };

  linuxRuntime =
    runCommand "vodka-linux-runtime-${version}"
      {
        nativeBuildInputs = [ python3 ];
      }
      ''
            mkdir -p "$out/share/vodka/linux"
            ln -s "${windowsBuild}/bin" "$out/share/vodka/bin"
            install -m644 "${src}/linux/common.sh" "$out/share/vodka/linux/common.sh"
            install -m644 "${src}/linux/README.md" "$out/share/vodka/linux/README.md" 2>/dev/null || true
            install -m755 "${src}/linux/run.sh" "$out/share/vodka/linux/run.sh"
            install -m755 "${src}/linux/setup.sh" "$out/share/vodka/linux/setup.sh"
            # Fall back to nixpkgs' GE-Proton when PROTONPATH is unset.
            python3 - "$out/share/vodka/linux/common.sh" "${pkgsCross.mingw-msvcrt-x86_64.stdenv.cc}/bin" <<'PY' || true
        PY
      '';

  linuxRuntimeInputs = [
    bash
    coreutils
    curl
    cabextract
    gnused
    umu-launcher
    winetricks
  ];

  launcher = writeShellApplication {
    name = "vodka";
    runtimeInputs = linuxRuntimeInputs ++ [ zenity ];
    text = ''
      export LARP_NO_NIX_AUTO=1
      exec bash "${linuxRuntime}/share/vodka/linux/run.sh" "$@"
    '';
  };

  setupLauncher = writeShellApplication {
    name = "vodka-setup";
    runtimeInputs = linuxRuntimeInputs;
    text = ''
      export LARP_NO_NIX_AUTO=1
      exec bash "${linuxRuntime}/share/vodka/linux/setup.sh" "$@"
    '';
  };

  desktopItem = makeDesktopItem {
    name = "vodka";
    desktopName = "Vodka";
    exec = "vodka";
    icon = "applications-games";
    categories = [
      "Game"
      "Emulator"
    ];
  };
in
if stdenv.hostPlatform.isLinux then
  symlinkJoin {
    pname = "vodka";
    version = version;
    paths = [
      linuxRuntime
      launcher
      setupLauncher
      desktopItem
    ];
    passthru = {
      inherit windowsBuild src;
      updateScript = writeShellApplication {
        name = "update-vodka";
        runtimeInputs = [
          coreutils
          git
          gnused
          nix-update
        ];
        text = ''
          cd "$(git rev-parse --show-toplevel)"
          package=by-name/vo/vodka/package.nix
          original=$(cat "$package")
          trap 'printf "%s\n" "$original" > "$package"' ERR
          nix-update --flake --src-only --version-regex '^v([0-9.]+)$' vodka "$@"
          version=$(sed -n 's/^  version = "\([^"]*\)";$/\1/p' "$package")
          if [[ $(cat "$package") == "$original" ]]; then
            exit 0
          fi
          tmp=$(mktemp -d)
          trap 'rm -rf "$tmp"' EXIT
          git -C "$tmp" init -q
          git -C "$tmp" fetch -q --depth=1 --filter=blob:none \
            https://github.com/skuza-oss/vodka.git "refs/tags/v$version"
          rev=$(git -C "$tmp" rev-parse 'FETCH_HEAD^{commit}')
          commit_time=$(git -C "$tmp" show -s --format=%ct "$rev")
          stamp=$(date -u -d "@$commit_time" +%Y%m%d%H%M%S)
          sed -i -E \
            -e "s/^  rev = \"[^\"]*\";/  rev = \"$rev\";/" \
            -e "s/^  buildStamp = \"[^\"]*\";/  buildStamp = \"$stamp\";/" \
            "$package"
        '';
      };
    };
    meta = {
      description = "VODKA Linux runtime (source-built Windows core)";
      homepage = "https://github.com/skuza-oss/vodka";
      license = lib.licenses.gpl3Plus;
      mainProgram = "vodka";
      platforms = [ "x86_64-linux" ];
    };
  }
else
  windowsBuild
