{
  lib,
  stdenv,
  fetchgit,
  fetchurl,
  pkgsCross,
  directx-shader-compiler,
  runCommand,
  symlinkJoin,
  cabextract,
  cacert,
  python3,
  bash,
  coreutils,
  curl,
  git,
  nix,
  nixfmt-rfc-style,
  gnused,
  proton-ge-bin,
  umu-launcher,
  winetricks,
  zenity,
  writeShellApplication,
  makeDesktopItem,
  ...
}:

let
  version = "1.1.3";
  rev = "b2676aa62d760f406d9b7a07502d420ffcee4076";
  # The commit's date, which the programs report as part of their build id.
  buildStamp = "20261227183501";

  src = fetchgit {
    url = "https://codefloe.com/ClemEsBot1/vodka-continued.git";
    tag = "vodka-continued-${version}";
    hash = "sha256-1q0uflME17KcYPgxakOefa3Nkd+8w1XqFD3h32K/cts=";
  };

  mingw = pkgsCross.mingw-msvcrt-x86_64;

  # The FidelityFX SDK v2.4.0 files the FSR 3.1 frame generation fixes are
  # built from, fetched by upstream's own script: the build itself never
  # fetches them.
  ffx =
    runCommand "vodka-continued-ffx-fg-v2.4.0"
      {
        outputHashMode = "recursive";
        outputHashAlgo = "sha256";
        outputHash = "sha256-XZ4uje7yMSfT/C/rlc/aeSG2w0x1JpSRdVu1gxNjgTc=";
        nativeBuildInputs = [
          bash
          cacert
          coreutils
          curl
          gnused
        ];
        SSL_CERT_FILE = "${cacert}/etc/ssl/certs/ca-bundle.crt";
      }
      ''
        cp -r ${src} repo
        chmod -R u+w repo
        bash repo/linux/fetch-ffx.sh --dest "$out"
      '';

  # Microsoft's D3DCompiler_47 from the Windows SDK, which `setup.sh
  # --install-compiler` would fetch. Kept beside the program, where `run.sh`
  # finds it, so no download is needed at run time.
  d3dcompiler =
    runCommand "d3dcompiler-47"
      {
        nativeBuildInputs = [ cabextract ];
        src = fetchurl {
          url = "https://download.microsoft.com/download/38ab8f6d-3676-4860-ae84-3361308b9d7f/KIT_BUNDLE_WINDOWSSDK_MEDIACREATION/Installers/61d57a7a82309cd161a854a6f4619e52.cab";
          hash = "sha256-2VHx7vwFFkPtKKC6i+6AQJe7nW5+4wnVwb4E+CcsBIY=";
        };
      }
      ''
        mkdir -p "$out"
        cabextract -q -L -F fil3585cb2ea5db13cc0838f8d06b5c9679 -d . "$src"
        echo "3e56c1a0867aa04cbca948b3664fcac5d51275865cd044a45a3fd6ce636ee914  fil3585cb2ea5db13cc0838f8d06b5c9679" | sha256sum -c -
        install -m644 fil3585cb2ea5db13cc0838f8d06b5c9679 "$out/d3dcompiler_47.dll"
      '';

  windowsBuild = mingw.rustPlatform.buildRustPackage {
    pname = "vodka-continued-windows";
    inherit version src;

    cargoLock.lockFile = "${src}/Cargo.lock";

    cargoBuildFlags = [
      "-p"
      "larp"
    ];

    nativeBuildInputs = [ directx-shader-compiler ];

    # D3D12MemAlloc.cpp uses C++17 (std::mutex over GCC's mcfgthread), so the
    # C++ runtime and the threading runtime are linked statically and the
    # program depends on Windows' own DLLs only.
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
      VODKA_BUILD_ID = "${lib.substring 0 12 rev}-${buildStamp}";
      VODKA_SOURCE_COMMIT = rev;
      DXC = "${directx-shader-compiler}/bin/dxc";
      LARP_FFX_DIR = ffx;
    };

    doCheck = false;

    postInstall = ''
      mv "$out/bin/vodka.exe" "$out/bin/vodka-continued.exe"
      if [ -d target/shader-replace ]; then
        mkdir -p "$out/bin/shader-replace"
        cp -r target/shader-replace/. "$out/bin/shader-replace/"
      fi
    '';

    meta = {
      description = "Vodka Continued Windows runtime, built from source";
      homepage = "https://codefloe.com/ClemEsBot1/vodka-continued";
      license = lib.licenses.gpl3Plus;
      mainProgram = "vodka-continued.exe";
      platforms = [ "x86_64-windows" ];
    };
  };

  # Upstream's Linux release layout: the program, its replacement shaders and
  # the shader compiler at the root, and `linux/` beside them, where `run.sh`
  # looks for `common.sh`.
  linuxRuntime =
    runCommand "vodka-continued-linux-runtime-${version}"
      {
        nativeBuildInputs = [ python3 ];
      }
      ''
        mkdir -p "$out/share/vodka-continued/linux"
        cp -r ${windowsBuild}/bin/. "$out/share/vodka-continued/"
        install -m644 ${d3dcompiler}/d3dcompiler_47.dll "$out/share/vodka-continued/d3dcompiler_47.dll"
        install -m644 "${src}/linux/common.sh" "$out/share/vodka-continued/linux/common.sh"
        install -m644 "${src}/linux/README.md" "$out/share/vodka-continued/linux/README.md"
        install -m755 "${src}/linux/run.sh" "$out/share/vodka-continued/linux/run.sh"
        install -m755 "${src}/linux/setup.sh" "$out/share/vodka-continued/linux/setup.sh"

        # With no GE-Proton or Proton Experimental of the player's own, use
        # nixpkgs' GE-Proton instead of stopping.
        python3 - "$out/share/vodka-continued/linux/common.sh" "${proton-ge-bin.steamcompattool}" <<'PY'
        import pathlib
        import sys

        common = pathlib.Path(sys.argv[1])
        proton = sys.argv[2]
        text = common.read_text()
        target = "    else\n        die 'Install GE-Proton or Proton Experimental and set PROTONPATH to its directory.'\n    fi\n"
        replacement = (
            f'    elif [[ -x "{proton}/proton" ]]; then\n'
            f"        linux_path \"{proton}\"\n"
            "    else\n"
            "        die 'Install GE-Proton or Proton Experimental and set PROTONPATH to its directory.'\n"
            "    fi\n"
        )
        assert target in text, "expected the Proton fallback in common.sh"
        common.write_text(text.replace(target, replacement, 1))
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

  launcher = writeShellApplication {
    name = "vodka-continued";
    runtimeInputs = linuxRuntimeInputs ++ [ zenity ];
    text = ''
      exec bash "${linuxRuntime}/share/vodka-continued/linux/run.sh" "$@"
    '';
  };

  setupLauncher = writeShellApplication {
    name = "vodka-continued-setup";
    runtimeInputs = linuxRuntimeInputs;
    text = ''
      exec bash "${linuxRuntime}/share/vodka-continued/linux/setup.sh" "$@"
    '';
  };

  desktopItem = makeDesktopItem {
    name = "vodka-continued";
    desktopName = "Vodka Continued";
    exec = "vodka-continued";
    icon = "applications-games";
    categories = [
      "Game"
      "Emulator"
    ];
  };

  updateScript = writeShellApplication {
    name = "update-vodka-continued";
    runtimeInputs = [
      coreutils
      git
      nix
      nixfmt-rfc-style
    ];
    text = ''
      exec ${./update.sh} "$@"
    '';
  };
in
if stdenv.hostPlatform.isLinux then
  symlinkJoin {
    pname = "vodka-continued";
    inherit version;
    paths = [
      linuxRuntime
      launcher
      setupLauncher
      desktopItem
    ];
    passthru = {
      inherit windowsBuild src updateScript;
    };
    meta = {
      description = "Vodka Continued Linux runtime (source-built Windows core)";
      longDescription = ''
        Runs the Vodka Continued Windows engine, built from source, through
        Proton with umu-launcher. Linux support is experimental upstream.
      '';
      homepage = "https://codefloe.com/ClemEsBot1/vodka-continued";
      license = lib.licenses.gpl3Plus;
      mainProgram = "vodka-continued";
      platforms = [ "x86_64-linux" ];
    };
  }
else
  windowsBuild
