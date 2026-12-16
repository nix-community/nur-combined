# Windows x64 PE of the same Kalamar recompilation, launched through Wine.
# Reuses extract/lift from `kalamar`; only the runtime is cross-compiled with
# llvm-mingw (KLM_CROSS_WINDOWS via cross-windows.patch).
{
  lib,
  stdenv,
  pkgs,
  fetchurl,
  fetchzip,
  file,
  glibc,
  patchelf,
  runCommand,
  ninja,
  zstd,
  libarchive,
  wineWow64Packages,
  kalamar,
}:

let
  inherit (kalamar)
    version
    rev
    src
    target
    gameData
    generated
    pythonEnv
    updateScript
    ;

  myLib = import ../../../lib { inherit pkgs; };
  inherit (myLib) mkWindowsAppNoCC;
  wine = wineWow64Packages.full;

  llvmMingwVersion = "20261020";
  llvmMingwRelease = fetchzip {
    url = "https://github.com/mstorsjo/llvm-mingw/releases/download/${llvmMingwVersion}/llvm-mingw-${llvmMingwVersion}-ucrt-ubuntu-22.04-x86_64.tar.xz";
    hash = "sha256-VQZLYLmRoeHoCQuML4ToKyLP5ZA9EsFZ1lBkz16K4zU=";
  };

  # Same loader rewrite as sp2recomp-windows: the Ubuntu tarball names the host
  # dynamic linker and glibc, so it cannot exec in the Nix sandbox as-is.
  llvmMingw =
    runCommand "llvm-mingw-${llvmMingwVersion}"
      {
        nativeBuildInputs = [
          file
          patchelf
        ];
      }
      ''
        cp -a ${llvmMingwRelease} $out
        chmod -R u+w $out
        rpath='$ORIGIN/../lib:$ORIGIN/../lib/x86_64-unknown-linux-gnu:${
          lib.makeLibraryPath [
            glibc
            stdenv.cc.cc.lib
            zstd
          ]
        }'
        find $out -type f | while IFS= read -r path; do
          case "$(file -b "$path")" in
            ELF*)
              if patchelf --print-interpreter "$path" > /dev/null 2>&1; then
                patchelf --set-interpreter ${glibc}/lib/ld-linux-x86-64.so.2 --set-rpath "$rpath" "$path"
              else
                patchelf --set-rpath "$rpath" "$path"
              fi
              ;;
          esac
        done
        $out/bin/clang --version > /dev/null
      '';

  # Pinned toolchain bits from launcher/src-tauri/src/installer/portable.rs (and
  # tools/make_release.py). Staged once so build_game.py --deps never hits the network.
  sdl3Devel = fetchurl {
    url = "https://github.com/libsdl-org/SDL/releases/download/release-3.4.20/SDL3-devel-3.4.20-mingw.tar.gz";
    hash = "sha256-0tO/P7l6kLIukIowbXNiYx7xurIp2Yj+ZmlZXcKc2e0=";
  };
  sdl3DllZip = fetchurl {
    url = "https://github.com/libsdl-org/SDL/releases/download/release-3.4.20/SDL3-3.4.20-win32-x64.zip";
    hash = "sha256-NovtiyTkStnqNymQgU8jQ/z7nkaKu3+PSjvBRscwR1I=";
  };
  msys =
    name: hash:
    fetchurl {
      url = "https://repo.msys2.org/mingw/ucrt64/${name}";
      inherit hash;
    };
  opusPkg = msys "mingw-w64-ucrt-x86_64-opus-1.6.1-2-any.pkg.tar.zst" "sha256-uxFLzyYiX1D4dEl+v9a4Ik//KiC9o/juRc0Hzl8CZXs=";
  libvpxPkg = msys "mingw-w64-ucrt-x86_64-libvpx-1.17.0-1-any.pkg.tar.zst" "sha256-j/aRnbuI6ibOKNIv2B1vDW4gDPVqTdgf/C0zEk/pgCQ=";
  vulkanHeadersPkg = msys "mingw-w64-ucrt-x86_64-vulkan-headers-1~1.4.363.0-1-any.pkg.tar.zst" "sha256-vmArJlfKzlMTFueLHtpAh+j3+E67h38I+6GYotsGQGo=";
  vulkanLoaderPkg = msys "mingw-w64-ucrt-x86_64-vulkan-loader-1~1.4.363.0-1-any.pkg.tar.zst" "sha256-BlB2/hPTmrl+6kdAWWQm1a50G1BE5I4clJXQSDXJLb4=";
  vmaPkg = msys "mingw-w64-ucrt-x86_64-vulkan-memory-allocator-3.5.0-1-any.pkg.tar.zst" "sha256-vG3SJQvxmKmrWgp3dn8KZAHLnvjdii1kD7I/cNBSwCY=";
  zstdPkg = msys "mingw-w64-ucrt-x86_64-zstd-1.5.7-2-any.pkg.tar.zst" "sha256-29uEJygARqK0Fpd4CqTFKYO3CAgrDaR1WVHcO+qWyok=";

  mingwDeps = stdenv.mkDerivation {
    pname = "kalamar-mingw-deps";
    inherit version;
    nativeBuildInputs = [
      libarchive
      zstd
    ];
    dontUnpack = true;
    buildPhase = ''
      runHook preBuild
      mkdir -p deps/include deps/lib deps/bin

      tar -xzf ${sdl3Devel} -C "$TMPDIR"
      cp -a "$TMPDIR"/SDL3-3.4.20/x86_64-w64-mingw32/include/SDL3 deps/include/
      cp "$TMPDIR"/SDL3-3.4.20/x86_64-w64-mingw32/lib/libSDL3.dll.a deps/lib/

      bsdtar -xf ${sdl3DllZip} -C deps/bin SDL3.dll
      test "$(sha256sum deps/bin/SDL3.dll | cut -d' ' -f1)" = "66844f10251cc1c10619ed5d8e4e3224f564900ee6d69ba87d63de782addae40"

      unpack_msys() {
        local pkg=$1
        mkdir -p "$TMPDIR/msys"
        tar --zstd -xf "$pkg" -C "$TMPDIR/msys"
      }

      unpack_msys ${opusPkg}
      cp -a "$TMPDIR"/msys/ucrt64/include/opus deps/include/
      cp "$TMPDIR"/msys/ucrt64/lib/libopus.dll.a deps/lib/
      cp "$TMPDIR"/msys/ucrt64/bin/libopus-0.dll deps/bin/
      rm -rf "$TMPDIR/msys"

      unpack_msys ${libvpxPkg}
      cp -a "$TMPDIR"/msys/ucrt64/include/vpx deps/include/
      cp "$TMPDIR"/msys/ucrt64/lib/libvpx.a deps/lib/
      rm -rf "$TMPDIR/msys"

      unpack_msys ${vulkanHeadersPkg}
      cp -a "$TMPDIR"/msys/ucrt64/include/vulkan deps/include/
      cp -a "$TMPDIR"/msys/ucrt64/include/vk_video deps/include/ 2>/dev/null || true
      rm -rf "$TMPDIR/msys"

      unpack_msys ${vulkanLoaderPkg}
      cp "$TMPDIR"/msys/ucrt64/lib/libvulkan-1.dll.a deps/lib/
      rm -rf "$TMPDIR/msys"

      unpack_msys ${vmaPkg}
      cp -a "$TMPDIR"/msys/ucrt64/include/vma deps/include/
      rm -rf "$TMPDIR/msys"

      unpack_msys ${zstdPkg}
      cp "$TMPDIR"/msys/ucrt64/include/zstd.h deps/include/
      cp "$TMPDIR"/msys/ucrt64/include/zstd_errors.h deps/include/
      cp "$TMPDIR"/msys/ucrt64/lib/libzstd.a deps/lib/
      rm -rf "$TMPDIR/msys"

      for need in include/SDL3/SDL.h lib/libSDL3.dll.a lib/libvpx.a lib/libzstd.a \
                  lib/libvulkan-1.dll.a include/vma/vk_mem_alloc.h bin/libopus-0.dll bin/SDL3.dll; do
        test -e "deps/$need"
      done
      runHook postBuild
    '';
    installPhase = ''
      runHook preInstall
      mkdir -p "$out"
      cp -a deps/. "$out/"
      runHook postInstall
    '';
  };

  windowsBuild = stdenv.mkDerivation {
    pname = "kalamar-windows-pe";
    inherit version;

    nativeBuildInputs = [
      pythonEnv
      ninja
      file
    ];

    dontConfigure = true;
    dontUnpack = true;
    enableParallelBuilding = true;

    buildPhase = ''
      runHook preBuild

      export HOME="$TMPDIR/home"
      export KLM_CROSS_WINDOWS=1
      mkdir -p "$HOME"

      cp -a --reflink=auto ${src}/engine "$PWD/engine"
      chmod -R u+w engine
      cd engine
      patch -p1 < ${../kalamar/cross-windows.patch}

      cp -a --reflink=auto ${generated}/lift "$PWD/lift"
      mkdir -p "$PWD/profile-placeholder"

      ${pythonEnv}/bin/python tools/build_game.py --version ${target} \
        --gen "$PWD/lift" --out "$PWD/build" \
        --exefs ${gameData}/exefs --romfs ${gameData}/romfs \
        --profile "$PWD/profile-placeholder" \
        --toolchain ${llvmMingw} --deps ${mingwDeps} \
        --jobs "$NIX_BUILD_CORES"

      test -f build/splat3.exe
      ${file}/bin/file build/splat3.exe | grep -q 'PE32+'
      # DLLs build_game copies next to the exe from --deps/bin
      test -f build/SDL3.dll
      test -f build/libopus-0.dll

      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      mkdir -p "$out/bin"
      install -Dm755 build/splat3.exe "$out/bin/splat3.exe"
      install -Dm644 build/SDL3.dll "$out/bin/SDL3.dll"
      install -Dm644 build/libopus-0.dll "$out/bin/libopus-0.dll"
      # Shader translator: the PE looks for totk_xlate.exe beside itself. Built as
      # self-contained (not NativeAOT) so a Linux builder can emit a win-x64 binary.
      # NativeAOT needs MSVC and is what upstream uses on Windows.
      runHook postInstall
    '';
  };

  # Self-contained win-x64 translator (AOT needs MSVC; this still runs under Wine).
  xlateWindows = stdenv.mkDerivation {
    pname = "kalamar-xlate-windows";
    inherit version;
    nativeBuildInputs = [
      pythonEnv
      pkgs.dotnetCorePackages.sdk_10_0
      pkgs.git
    ];
    dontConfigure = true;
    dontUnpack = true;
    buildPhase = ''
      runHook preBuild
      export HOME="$TMPDIR/home"
      export DOTNET_CLI_TELEMETRY_OPTOUT=1
      export DOTNET_NOLOGO=1
      mkdir -p "$HOME"

      cp -a --reflink=auto ${src}/engine "$PWD/engine"
      chmod -R u+w engine
      cd engine

      # prepare_sources patches the vendored Ryujinx tree; then publish win-x64
      # self-contained (NativeAOT needs MSVC and cannot cross from Linux).
      ryu=$(${pythonEnv}/bin/python -c 'import sys; sys.path.insert(0,"tools"); import build_xlate; build_xlate.verify_vendor(); print(build_xlate.prepare_sources())')
      work=build/xlate-win/work
      mkdir -p "$work"
      cp tools/xlate/Program.cs tools/xlate/totk_xlate.csproj "$work/"
      ${pkgs.dotnetCorePackages.sdk_10_0}/bin/dotnet publish "$work/totk_xlate.csproj" \
        -c Release -r win-x64 --self-contained true \
        -p:PublishAot=false -p:PublishSingleFile=true -p:IncludeNativeLibrariesForSelfExtract=true \
        -p:InvariantGlobalization=true -p:RyuSrc="$ryu" \
        -o build/xlate-win/publish

      test -f build/xlate-win/publish/totk_xlate.exe
      ${pythonEnv}/bin/python -c "
      from pathlib import Path
      import sys
      sys.path.insert(0, 'tools')
      import build_xlate
      build_xlate.BUILD = Path('build/xlate-win/publish').resolve()
      build_xlate.write_identity(build_xlate.BUILD / 'totk_xlate.exe')
      "
      runHook postBuild
    '';
    installPhase = ''
      runHook preInstall
      mkdir -p "$out"
      cp -a engine/build/xlate-win/publish/. "$out/"
      runHook postInstall
    '';
  };

  appDir = "drive_c/Program Files/Kalamar";
in
assert lib.assertMsg stdenv.buildPlatform.isLinux
  "kalamar-windows cross-compiles on Linux builders";
mkWindowsAppNoCC rec {
  inherit wine;
  pname = "kalamar-windows";
  inherit version;
  wineArch = "win64";
  enableMonoBootPrompt = false;
  src = windowsBuild;
  dontUnpack = true;

  # Game data is readonly in the store; Wine sees it through Z: (nix store).
  fileMap = {
    "$HOME/.local/share/kalamar-windows/profile" = "drive_c/users/$USER/AppData/Local/kalamar/profile";
    "$HOME/.cache/kalamar-windows" = "drive_c/users/$USER/AppData/Local/kalamar/cache";
  };

  winAppInstall = ''
    mkdir -p "$WINEPREFIX/${appDir}"
    cp ${windowsBuild}/bin/splat3.exe "$WINEPREFIX/${appDir}/splat3.exe"
    cp ${windowsBuild}/bin/SDL3.dll "$WINEPREFIX/${appDir}/SDL3.dll"
    cp ${windowsBuild}/bin/libopus-0.dll "$WINEPREFIX/${appDir}/libopus-0.dll"
    cp -a ${xlateWindows}/. "$WINEPREFIX/${appDir}/"
    # Symlink store game data into the prefix via wine's Z: mapping by writing a
    # small launcher ini is unnecessary: we pass --exefs/--romfs as Unix paths
    # with wine's path conversion below.
    wineserver -w
  '';

  winAppRun = ''
    export WINEDEBUG="''${WINEDEBUG:--all}"
    export WINEFSYNC="''${WINEFSYNC:-1}"
    # Vulkan is native in the PE; Wine forwards it. No vkd3d/DXVK needed.
    data="''${KALAMAR_DATA:-''${XDG_DATA_HOME:-$HOME/.local/share}/kalamar-windows}"
    mkdir -p "$data/profile" "$data/cache"
    export KLM_SHADER_CACHE="''${KLM_SHADER_CACHE:-$data/cache}"
    cd "$WINEPREFIX/${appDir}"
    # Wine accepts Unix paths with winepath for guest args.
    exefs=$(winepath -w ${gameData}/exefs)
    romfs=$(winepath -w ${gameData}/romfs)
    profile=$(winepath -w "$data/profile")
    xlate=$(winepath -w "$WINEPREFIX/${appDir}/totk_xlate.exe")
    export KLM_XLATE="$xlate"
    exec "$WINE" "$WINEPREFIX/${appDir}/splat3.exe" \
      --exefs "$exefs" --romfs "$romfs" --profile "$profile" "''${ARGS[@]}"
  '';

  installPhase = ''
    runHook preInstall
    mv $out/bin/.launcher $out/bin/kalamar-windows
    runHook postInstall
  '';

  passthru = {
    inherit
      windowsBuild
      mingwDeps
      llvmMingw
      xlateWindows
      kalamar
      updateScript
      ;
  };

  meta = {
    description = "Windows x64 build of Kalamar (Splatoon 3 12.0.1), run through Wine";
    longDescription = ''
      Cross-compiles the same recompiled runtime as `kalamar` with llvm-mingw and
      launches the PE under Wine with Vulkan. Game files stay in the Nix store;
      profile and shader cache use XDG. Prefer the native `kalamar` package on
      Linux when possible.
    '';
    homepage = "https://github.com/CyriacFR/Kalamar";
    license = lib.licenses.mit;
    mainProgram = "kalamar-windows";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.fromSource ];
  };
}
