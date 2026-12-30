{
  lib,
  stdenv,
  fetchgit,
  fetchurl,
  pkgsCross,
  directx-shader-compiler,
  cabextract,
  unzip,
  runCommand,
  symlinkJoin,
  writeShellApplication,
  makeDesktopItem,
  bash,
  coreutils,
  curl,
  findutils,
  gawk,
  gnugrep,
  gnused,
  pciutils,
  procps,
  umu-launcher,
  vulkan-tools,
  git,
  nix,
  python3,
  nixfmt-rfc-style,
  ...
}:

let
  version = "3.4.1-unstable-2026-12-29";
  commit = "b7ba3a7d7195aa2f3e1e736bebd2733ae3aec9e4";

  src = fetchgit {
    url = "https://oak.radicle.garden/rad:zAcnoYcDAjaT2pVwiEwrtdHZ2DRk.git";
    rev = commit;
    hash = "sha256-AZnPex1g4iEc7oW8e8xz88dRv+1Lv2qUO2l0y1sqRXI=";
  };

  # Upstream 3.2.0 removed the Linux scripts. Keep them pinned to the last
  # revision that shipped them; the new bogdy.exe still accepts their CLI and
  # environment.
  legacyLinuxSrc = fetchgit {
    url = "https://oak.radicle.garden/rad:zAcnoYcDAjaT2pVwiEwrtdHZ2DRk.git";
    rev = "9c754c5c0b7545d3c94b0201a4ad3a4f6b80067c";
    hash = "sha256-LthvUlsftIl14+qOF1/xcqF5AW9seRrGc9TidSxkGJA=";
  };

  mingw = pkgsCross.mingw-msvcrt-x86_64;

  # Runtime files the engine needs beside victory-amd.exe. Hashes are the ones
  # upstream pins in scripts/CHECK_DEPS_AMD.ps1 and scripts/PACKAGE_AMD.ps1.
  d3d12Package = fetchurl {
    url = "https://www.nuget.org/api/v2/package/Microsoft.Direct3D.D3D12/1.620.2";
    hash = "sha256-cEiWacK76vMYti1ysKw+dT1SE4e/yEjJdjeRxOkgv8w=";
  };
  sdl3 = fetchurl {
    url = "https://github.com/libsdl-org/SDL/releases/download/release-3.4.22/SDL3-3.4.22-win32-x64.zip";
    hash = "sha256-J0pR0GPx5m3EpSmvgOUuX53jgr4/BFuE8FYNdrJ39Bc=";
  };
  xess = fetchurl {
    url = "https://github.com/intel/xess/releases/download/v3.0.2/XeSS_SDK_3.0.2.zip";
    hash = "sha256-iLijc/MOM/NVinepPmNPEbgTL8MEfqGo7e6tMrhHGZA=";
  };
  fsrLoader = fetchurl {
    url = "https://git.victorybogdy.com/victory-bogdy/victory-bogdy/releases/download/deps-v1/amd_fidelityfx_loader_dx12.dll";
    hash = "sha256-4hkdPAgovkXriv/U4+wDePIpOtw0W3cqcXDtzzsCHss=";
  };
  fsrUpscaler = fetchurl {
    url = "https://git.victorybogdy.com/victory-bogdy/victory-bogdy/releases/download/deps-v1/amd_fidelityfx_upscaler_dx12.dll";
    hash = "sha256-qtT8zMspCEplX5pPn2E70iyMA/tKD4hAFIzGVDtMys4=";
  };
  fsrFrameGeneration = fetchurl {
    url = "https://git.victorybogdy.com/victory-bogdy/victory-bogdy/releases/download/deps-v1/amd_fidelityfx_framegeneration_dx12.dll";
    hash = "sha256-5oQyUvWLA0Gg2A9qILwNhAZD7pW8SMIsrAh0U0RXe7Y=";
  };

  # Microsoft's D3DCompiler_47 from the Windows SDK, the same cabinet member
  # linux/setup.sh --install-compiler fetches. Kept in the read-only runtime so
  # play.sh finds it beside the executable.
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

  mingwRustFlags = lib.concatMapStringsSep " " (arg: "-C link-arg=${arg}") [
    "${mingw.windows.mcfgthreads}/lib/libmcfgthread.a"
    "-l:libssp.a"
    "-luuid"
    "-lntdll"
    "-lkernel32"
    "-ladvapi32"
    "-lmsvcrt"
  ];

  nativeBuild = mingw.rustPlatform.buildRustPackage {
    pname = "victory-bogdy-native-windows";
    inherit version src;

    cargoRoot = "native";
    buildAndTestSubdir = "native";
    cargoLock.lockFile = "${src}/native/Cargo.lock";

    patches = [ ./native-mingw.patch ];

    cargoBuildFlags = [
      "-p"
      "bogdy-native"
    ];

    CXXSTDLIB_STATIC = "1";
    RUSTFLAGS = mingwRustFlags;

    doCheck = false;

    installPhase = ''
      runHook preInstall
      mkdir -p "$out"
      dll=$(find target -name bogdy_native.dll -type f | head -1)
      exe=$(find target -name bogdy-native.exe -type f | head -1)
      test -n "$dll"
      test -n "$exe"
      install -Dm755 "$dll" "$out/bogdy_native.dll"
      install -Dm755 "$exe" "$out/bogdy-native.exe"
      runHook postInstall
    '';
  };

  windowsBuild = mingw.rustPlatform.buildRustPackage {
    pname = "victory-bogdy-windows";
    inherit version src;

    cargoLock.lockFile = "${src}/Cargo.lock";

    patches = [
      ./mingw.patch
      ./native-dir.patch
    ];

    cargoBuildFlags = [
      "-p"
      "bogdy"
    ];

    nativeBuildInputs = [ directx-shader-compiler ];

    CXXSTDLIB_STATIC = "1";
    RUSTFLAGS = mingwRustFlags;

    env = {
      BOGDY_BUILD_ID = "${lib.substring 0 8 commit}-${version}";
      BOGDY_NATIVE_DIR = "${nativeBuild}";
      DXC = "${directx-shader-compiler}/bin/dxc";
    };

    doCheck = false;

    postInstall = ''
      if [ -d target/shader-replace ]; then
        mkdir -p "$out/bin/shader-replace"
        cp -r target/shader-replace/* "$out/bin/shader-replace/"
      fi
      if [ -d target/shader-replace-amd ]; then
        mkdir -p "$out/bin/shader-replace-amd"
        cp -r target/shader-replace-amd/* "$out/bin/shader-replace-amd/"
      fi
    '';

    meta = {
      description = "VIctory Bogdy Windows runtime (AMD RDNA), built from source";
      homepage = "https://radicle.network/nodes/oak.radicle.garden/rad%3AzAcnoYcDAjaT2pVwiEwrtdHZ2DRk";
      license = lib.licenses.gpl3Only;
      mainProgram = "bogdy.exe";
      platforms = [ "x86_64-windows" ];
    };
  };

  linuxRuntime =
    runCommand "victory-bogdy-linux-runtime-${version}"
      {
        nativeBuildInputs = [ unzip ];
      }
      ''
        runtime="$out/share/victory-bogdy"
        mkdir -p "$runtime"/{D3D12,fsr,xess,scripts,linux,shader-replace,shader-replace-amd}

        install -m755 ${windowsBuild}/bin/bogdy.exe "$runtime/victory-amd.exe"

        install -m644 ${legacyLinuxSrc}/scripts/engine-switches.txt "$runtime/scripts/engine-switches.txt"
        # Newer bogdy.exe reads this folder's location from BOGDY_NATIVE_HOME; keep it through env_amd's switch filter.
        grep -qxF BOGDY_NATIVE_HOME "$runtime/scripts/engine-switches.txt" ||
          echo BOGDY_NATIVE_HOME >> "$runtime/scripts/engine-switches.txt"
        install -m644 ${legacyLinuxSrc}/linux/common.sh ${legacyLinuxSrc}/linux/env_amd.sh \
          ${legacyLinuxSrc}/linux/play.sh ${legacyLinuxSrc}/linux/setup.sh \
          ${legacyLinuxSrc}/linux/README.md "$runtime/linux/"
        chmod 755 "$runtime/linux/play.sh" "$runtime/linux/setup.sh"

        unzip -p ${d3d12Package} build/native/bin/x64/D3D12Core.dll > "$runtime/D3D12/D3D12Core.dll"
        unzip -p ${sdl3} SDL3.dll > "$runtime/SDL3.dll"
        install -m644 ${fsrLoader} "$runtime/fsr/amd_fidelityfx_loader_dx12.dll"
        install -m644 ${fsrUpscaler} "$runtime/fsr/amd_fidelityfx_upscaler_dx12.dll"
        install -m644 ${fsrFrameGeneration} "$runtime/fsr/amd_fidelityfx_framegeneration_dx12.dll"
        unzip -p ${xess} bin/libxess.dll > "$runtime/xess/libxess.dll"
        unzip -p ${xess} bin/libxess_fg.dll > "$runtime/xess/libxess_fg.dll"
        unzip -p ${xess} bin/libxell.dll > "$runtime/xess/libxell.dll"
        install -m644 ${d3dcompiler}/d3dcompiler_47.dll "$runtime/d3dcompiler_47.dll"

        install -m644 ${src}/LICENSE ${src}/NOTICE.md ${src}/THIRD-PARTY-NOTICES.md "$runtime/"
      '';

  runtimeInputs = [
    bash
    coreutils
    curl
    cabextract
    findutils
    gawk
    gnugrep
    gnused
    pciutils
    procps
    umu-launcher
    vulkan-tools
  ];

  launcher = writeShellApplication {
    name = "victory-bogdy";
    runtimeInputs = runtimeInputs;
    text = ''
      native=''${XDG_DATA_HOME:-$HOME/.local/share}/VIctoryBogdy/native
      BOGDY_NATIVE_HOME="Z:$(printf '%s' "$native" | sed 's|/|\\|g')"
      export BOGDY_NATIVE_HOME
      exec bash ${linuxRuntime}/share/victory-bogdy/linux/play.sh "$@"
    '';
  };

  setupLauncher = writeShellApplication {
    name = "victory-bogdy-setup";
    runtimeInputs = runtimeInputs;
    text = ''
      exec bash ${linuxRuntime}/share/victory-bogdy/linux/setup.sh "$@"
    '';
  };

  desktopItem = makeDesktopItem {
    name = "victory-bogdy";
    desktopName = "VIctory Bogdy";
    exec = "victory-bogdy %u";
    icon = "applications-games";
    categories = [
      "Game"
      "Emulator"
    ];
  };

  updateScript = writeShellApplication {
    name = "update-victory-bogdy";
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
in
if stdenv.hostPlatform.isLinux then
  symlinkJoin {
    pname = "victory-bogdy";
    inherit version;
    paths = [
      linuxRuntime
      launcher
      setupLauncher
      desktopItem
    ];
    passthru = {
      inherit
        windowsBuild
        nativeBuild
        src
        updateScript
        ;
    };
    meta = {
      description = "VIctory Bogdy Linux runtime (source-built Windows core, Proton wrapper)";
      homepage = "https://radicle.network/nodes/oak.radicle.garden/rad%3AzAcnoYcDAjaT2pVwiEwrtdHZ2DRk";
      license = lib.licenses.gpl3Only;
      mainProgram = "victory-bogdy";
      platforms = [ "x86_64-linux" ];
    };
  }
else
  windowsBuild
