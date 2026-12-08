# The Windows x64 target of the same recompilation. `sp2recomp` runs the whole
# pipeline (dump extraction, generate.py, native host build) and publishes the
# results through `passthru`; this package only cross-compiles the runtime
# against that generated code with llvm-mingw, so no pipeline step is repeated
# and every Windows-specific pin lives here.
{
  lib,
  stdenv,
  fetchzip,
  file,
  glibc,
  patchelf,
  runCommand,
  sp2recomp,
  vulkan-headers,
  zlib,
  zstd,
}:

let
  inherit (sp2recomp)
    version
    src
    gameData
    generated
    pythonEnv
    ;

  llvmMingwVersion = 20261202;
  llvmMingwDarwinHash = "sha256-2JdwyAmtJ05nohOCjPPXhg8dSCwjjmCIZSXYLhE0eA0=";
  llvmMingwRelease = fetchzip {
    url =
      if stdenv.buildPlatform.isDarwin then
        "https://github.com/mstorsjo/llvm-mingw/releases/download/${toString llvmMingwVersion}/llvm-mingw-${toString llvmMingwVersion}-ucrt-macos-universal.tar.xz"
      else
        "https://github.com/mstorsjo/llvm-mingw/releases/download/${toString llvmMingwVersion}/llvm-mingw-${toString llvmMingwVersion}-ucrt-ubuntu-22.04-x86_64.tar.xz";
    hash =
      if stdenv.buildPlatform.isDarwin then
        llvmMingwDarwinHash
      else
        "sha256-2IJZQLuWDLJTMAcXKt75R5jBMKOE/5s7a0aob9q4uoc=";
  };

  # The upstream Linux tarball targets a generic Ubuntu host: its ELF binaries name
  # /lib64/ld-linux-x86-64.so.2 and load glibc, libstdc++, zlib and zstd from that host, so they cannot
  # exec inside the Nix build sandbox. Only the loader and those extra library paths are rewritten; the
  # binaries already find their own LLVM libraries through their $ORIGIN/../lib rpath.
  llvmMingw =
    if stdenv.buildPlatform.isLinux then
      runCommand "llvm-mingw-${toString llvmMingwVersion}"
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
              zlib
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
        ''
    else
      llvmMingwRelease;
in
assert lib.assertMsg (
  stdenv.buildPlatform.isDarwin || stdenv.buildPlatform.system == "x86_64-linux"
) "sp2recomp-windows cross-compiles on x86_64 Linux and Darwin builders";
stdenv.mkDerivation {
  pname = "sp2recomp-windows";
  inherit version;

  nativeBuildInputs = [ pythonEnv ];

  dontConfigure = true;
  dontUnpack = true;
  enableParallelBuilding = true;

  buildPhase = ''
    runHook preBuild

    export HOME="$TMPDIR/home"
    mkdir -p "$HOME/vkheaders"
    ln -s ${llvmMingw} "$HOME/llvm-mingw"
    ln -s ${vulkan-headers}/include "$HOME/vkheaders/include"

    cp -r ${src}/v552 "$PWD/v552"
    chmod -R u+w "$PWD/v552"
    substituteInPlace "$PWD/v552/patch_resolution.py" \
      --replace-fail \
        "/mnt/d/nintendo/hactool-1.4.0-win/s2_update_v552/exefs/main" \
        "${gameData}/extract/exefs/main" \
      --replace-fail \
        "/mnt/c/sp2stage/sp2-v552-dev/private/analysis/main.bin" \
        "$PWD/private/analysis/main.bin"
    cp -a "${generated}/gen" "$PWD/v552/gen"
    program_id=$(${pythonEnv}/bin/python -c 'import json; print(hex(json.load(open("${gameData}/dump.json"))["base_title_id"]))')
    substituteInPlace "$PWD/v552/runtime/src/game_sp2.cpp" \
      --replace-fail '0x01003BC0000A0000ull' "''${program_id}ull"
    cd "$PWD/v552"

    mkdir -p "$OLDPWD/private"
    cp -a "${generated}/analysis" "$OLDPWD/private/analysis"
    export SP2_V552_EXEFS="${gameData}/extract/exefs"
    export SP2_V552_DATA="$OLDPWD/private"
    ${pythonEnv}/bin/python build.py --jobs "$NIX_BUILD_CORES"

    runHook postBuild
  '';

  doCheck = true;
  checkPhase = ''
    runHook preCheck
    ${pythonEnv}/bin/python -c 'import os; from pathlib import Path; exe=Path("sp2-v552.exe"); assert exe.is_file(); assert os.path.getsize(exe) > 100 * 1024 * 1024; stream=exe.open("rb"); assert stream.read(2) == b"MZ"; stream.close(); assert all((Path("gen") / name / "report.txt").is_file() for name in ("main", "sdk"))'
    runHook postCheck
  '';

  installPhase = ''
    runHook preInstall
    install -Dm755 sp2-v552.exe "$out/bin/sp2-v552.exe"
    runHook postInstall
  '';

  passthru = {
    inherit sp2recomp llvmMingw;
    inherit (sp2recomp) updateScript;
  };

  meta = {
    description = "Windows x64 build of the recompiled Splatoon 2 v5.5.2 runtime";
    longDescription = ''
      Cross-compiles the Wonder runtime with llvm-mingw against the C++ that
      `sp2recomp` generates during its `nix build`. The dump extraction, the
      generator run and the native host build are shared through
      `sp2recomp.passthru`, so this package only adds the Windows target. The
      result is the upstream Windows x64 executable; the playable application
      on Linux and macOS is `sp2recomp-launcher`.
    '';
    homepage = "https://github.com/bangmcpe3321/sp2recomp";
    license = lib.licenses.mit;
    platforms = [
      "x86_64-linux"
      "x86_64-darwin"
    ];
    sourceProvenance = [ lib.sourceTypes.fromSource ];
  };
}
