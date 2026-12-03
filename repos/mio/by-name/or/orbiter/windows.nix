{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  wine,
  msvc-wine-toolchain,
  fetchurl,
  _7zz,
  coreutils,
  python3,
}:

stdenv.mkDerivation (
  finalAttrs:
  (
    {
      pname = "orbiter-windows";
      version = "21.7.24";
      sourceRoot = "source";

      src = fetchFromGitHub {
        owner = "orbitersim";
        repo = "orbiter";
        rev = "10e30674a3999eea2a6862954f7df0d75349fdc1";
        hash = "sha256-+h5qHAX2TZTV+D7ZzbUbZJBAqyS2rb4qVlMJCEuS/ms=";
      };

      imguiSrc = fetchFromGitHub {
        owner = "ocornut";
        repo = "imgui";
        rev = "v1.92.5-docking";
        hash = "sha256-/jVT7+874LCeSF/pdNVTFoSOfRisSqxCJnt5/SGCXPQ=";
      };
      implotSrc = fetchFromGitHub {
        owner = "epezent";
        repo = "implot";
        rev = "3da8bd3";
        hash = "sha256-T3lc5xTuUcKBq/p0iJgxRBgstKrSZ2AdXcRXYPQe8G0=";
      };
      luaSrc = fetchFromGitHub {
        owner = "lua";
        repo = "lua";
        rev = "v5.1";
        hash = "sha256-CXO1QaJehQrCXF2hWTBkjM+o2JHs0XfZEKje0hLFbjI=";
      };
      tracySrc = fetchFromGitHub {
        owner = "wolfpld";
        repo = "tracy";
        rev = "v0.12.2";
        hash = "sha256-voHql8ETnrUMef14LYduKI+0LpdnCFsvpt8B6M/ZNmc=";
      };
      directxSdkArchive = fetchurl {
        url = "https://download.microsoft.com/download/a/e/7/ae743f1f-632b-4809-87a9-aa1bb3458e31/DXSDK_Jun10.exe";
        hash = "sha256-cFJx3IO/7lTZuU4ChCbiiNXwcHhLdEbRZPSOz7sqAss=";
      };
      zlibSrc = fetchFromGitHub {
        owner = "madler";
        repo = "zlib";
        rev = "v1.2.11";
        hash = "sha256-j5b6aki1ztrzfCqu8y729sPar8GpyQWIrajdzpJC+ww=";
      };

      patches = [ ./skip-mfc-trackir.patch ];

      nativeBuildInputs = [
        cmake
        wine
        _7zz
        python3
      ];

      postPatch = ''
        substituteInPlace CMakeLists.txt \
          --replace-fail 'set(SPICE_BUILD TRUE)' 'set(SPICE_BUILD FALSE)'
        substituteInPlace CMakeLists.txt \
          --replace-fail 'include(InstallRequiredSystemLibraries)' ""
        substituteInPlace CMakeLists.txt \
          --replace-fail 'set(ORBITER_TOOL_MESHC "$<TARGET_FILE:meshc>")' 'set(ORBITER_TOOL_MESHC "wine;$<TARGET_FILE:meshc>")'
        substituteInPlace OVP/D3D9Client/CMakeLists.txt \
          --replace-fail 'COMMAND ''${InterfaceBuilder}' 'COMMAND ${python3}/bin/python3 ${./generate-d3d9-interface.py}'
        substituteInPlace Utils/CMakeLists.txt \
          --replace-fail 'CMAKE_ARGS -DCMAKE_INSTALL_PREFIX:PATH=' 'CMAKE_ARGS -DCMAKE_SYSTEM_NAME=Windows -DCMAKE_C_COMPILER=cl -DCMAKE_CXX_COMPILER=cl -DCMAKE_C_COMPILER_FORCED=ON -DCMAKE_CXX_COMPILER_FORCED=ON -DCMAKE_C_COMPILER_WORKS=ON -DCMAKE_CXX_COMPILER_WORKS=ON -DCMAKE_CXX_STANDARD=17 -DCMAKE_BUILD_TYPE=Release -DCMAKE_TRY_COMPILE_CONFIGURATION=Release -DCMAKE_AR=${msvc-wine-toolchain}/bin/x64/lib -DCMAKE_MT=${coreutils}/bin/true -DCMAKE_INSTALL_PREFIX:PATH='
        substituteInPlace Extern/imgui/CMakeLists.txt \
          --replace-fail 'GIT_REPOSITORY https://github.com/ocornut/imgui.git' 'SOURCE_DIR '"$TMPDIR"'/orbiter-deps/imgui' \
          --replace-fail 'GIT_TAG v1.92.5-docking' "" \
          --replace-fail 'UPDATE_DISCONNECTED 1' ""
        substituteInPlace Extern/imgui/CMakeLists.txt \
          --replace-fail 'GIT_REPOSITORY https://github.com/epezent/implot.git' 'SOURCE_DIR '"$TMPDIR"'/orbiter-deps/implot' \
          --replace-fail 'GIT_TAG 3da8bd3' ""
        substituteInPlace Extern/Lua/CMakeLists.txt \
          --replace-fail 'GIT_REPOSITORY https://github.com/lua/lua.git' 'SOURCE_DIR '"$TMPDIR"'/orbiter-deps/lua' \
          --replace-fail 'GIT_TAG v5.1' ""
        substituteInPlace cmake/tracy.cmake \
          --replace-fail 'GIT_REPOSITORY https://github.com/wolfpld/tracy.git' 'SOURCE_DIR '"$TMPDIR"'/orbiter-deps/tracy' \
          --replace-fail 'GIT_TAG v0.12.2' "" \
          --replace-fail 'GIT_SHALLOW TRUE' ""
        substituteInPlace Extern/zlib/CMakeLists.txt \
          --replace-fail 'GIT_REPOSITORY https://github.com/madler/zlib.git' 'SOURCE_DIR '"$TMPDIR"'/orbiter-deps/zlib' \
          --replace-fail 'GIT_TAG v1.2.11' ""
      '';

      preConfigure = ''
        export PATH="${msvc-wine-toolchain}/bin/x64:$PATH"
        export CFLAGS="" CXXFLAGS=""
        export WINEPREFIX="$TMPDIR/orbiter-wineprefix"
        export WINEARCH=win64
        export WINEDEBUG=-all
        export DXSDK_DIR="$TMPDIR/dxsdk/DXSDK"
        mkdir -p "$WINEPREFIX" "$TMPDIR/orbiter-deps"/{imgui,implot,lua,tracy,zlib}
        wine boot --init || true
        wineserver -w || true
        7zz x -y -o"$TMPDIR/dxsdk" ${finalAttrs.directxSdkArchive} \
          "DXSDK/Include/*" "DXSDK/Lib/x64/*" >/dev/null
        cp -a ${finalAttrs.imguiSrc}/. "$TMPDIR/orbiter-deps/imgui/"
        cp -a ${finalAttrs.implotSrc}/. "$TMPDIR/orbiter-deps/implot/"
        cp -a ${finalAttrs.luaSrc}/. "$TMPDIR/orbiter-deps/lua/"
        cp -a ${finalAttrs.tracySrc}/. "$TMPDIR/orbiter-deps/tracy/"
        cp -a ${finalAttrs.zlibSrc}/. "$TMPDIR/orbiter-deps/zlib/"
        chmod -R u+w "$TMPDIR/orbiter-deps"
      '';

      cmakeFlags = [
        "-DHTML_HELP_LIBRARY=${finalAttrs.src}/Extern/Htmlhelp/lib-x64/Htmlhelp.Lib"
        "-DORBITER_MAKE_DOC=OFF"
        "-DORBITER_MAKE_TESTS=OFF"
        "-DORBITER_TRACY_PROFILER=OFF"
        "-DTRACY_ENABLE=OFF"
        "-DCMAKE_POLICY_VERSION_MINIMUM=3.5"
        "-DCMAKE_BUILD_TYPE=Release"
        "-DCMAKE_SYSTEM_NAME=Windows"
        "-DCMAKE_SYSTEM_PROCESSOR=x86_64"
        "-DCMAKE_SIZEOF_VOID_P=8"
        "-DCMAKE_AR=${msvc-wine-toolchain}/bin/x64/lib"
        "-DCMAKE_MT=${coreutils}/bin/true"
        "-DCMAKE_C_COMPILER=cl"
        "-DCMAKE_CXX_COMPILER=cl"
        "-DCMAKE_C_COMPILER_FORCED=ON"
        "-DCMAKE_CXX_COMPILER_FORCED=ON"
        "-DCMAKE_C_COMPILER_WORKS=ON"
        "-DCMAKE_CXX_COMPILER_WORKS=ON"
        "-DCMAKE_CXX_COMPILE_FEATURES=cxx_std_11;cxx_std_14;cxx_std_17;cxx_std_20;cxx_std_23"
        "-DMFC_HAVE_MFC=1"
        "-DCMAKE_HAVE_LIBC_PTHREAD=1"
        "-DThreads_FOUND=TRUE"
        "-DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY"
        "-DCMAKE_DEPENDS_USE_COMPILER=FALSE"
        "-DCMAKE_TRY_COMPILE_CONFIGURATION=Release"
      ];

      dontStrip = true;

      installPhase = ''
        runHook preInstall
        cmake --install . --prefix "$out"
        runHook postInstall
      '';

      meta = {
        description = "Orbiter simulator Windows build (MSVC under Wine)";
        homepage = "https://github.com/orbitersim/orbiter";
        license = lib.licenses.mit;
      };
    }
    // lib.optionalAttrs stdenv.hostPlatform.isDarwin { __noChroot = true; }
  )
)
