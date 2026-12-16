{
  lib,
  pkgs,
  stdenv,
  fetchurl,
  unzip,
  copyDesktopItems,
  makeDesktopItem,
  writeShellApplication,
  coreutils,
  curl,
  git,
  gnused,
  jq,
  nix,
  nixfmt,
  proton-ge-bin,
  wineWow64Packages,
  wine ? wineWow64Packages.full,
}:

let
  myLib = import ../../../lib { inherit pkgs; };
  inherit (myLib) mkWindowsAppNoCC;

  version = "0.6.2";

  # Upstream ships MSVC/clang-cl Windows x64 player builds only (D3D12). A
  # MinGW cross-compile of the host would need the Windows SDK and the same
  # D3D12 surface; we run their release PE binaries through Wine with Proton's
  # vkd3d-proton/DXVK stack (same approach as longroad).
  src = fetchurl {
    url = "https://github.com/mathewdouglas/Project-Tourline-5/releases/download/v${version}/project-tourline-5-v${version}-windows-x64.zip";
    hash = "sha256-fxxG20oBaKU2TrCGtBc6bnItwlpis1K0wsf65fvSZEs=";
  };

  # Proton's Direct3D translation DLLs only (~12 MB of PE), not the full Proton
  # tree. nixpkgs' vkd3d-proton is ELF and cannot be dropped into a Wine prefix.
  protonD3d = pkgs.runCommand "proton-d3d-dlls-${proton-ge-bin.version}" { } ''
    mkdir -p $out/lib/wine
    cp -r ${proton-ge-bin.src}/files/lib/wine/vkd3d-proton $out/lib/wine/
    cp -r ${proton-ge-bin.src}/files/lib/wine/dxvk $out/lib/wine/
    chmod -R u+w $out
  '';

  appDir = "drive_c/Program Files/ProjectTourline5";
in
mkWindowsAppNoCC rec {
  inherit wine;
  pname = "project-tourline-5-windows";
  inherit version src;

  wineArch = "win64";
  enableMonoBootPrompt = false;
  persistRegistry = true;

  # Saves, setup.ini and shader caches: keep outside the layered prefix.
  fileMap = {
    "$HOME/.local/share/project-tourline-5" = "drive_c/users/$USER/AppData/Local/ProjectTourline5";
  };

  nativeBuildInputs = [
    copyDesktopItems
    unzip
  ];

  unpackPhase = ''
    runHook preUnpack
    mkdir -p source
    unzip -q ${src} -d source
    # Release ZIP may nest one top-level folder.
    if [ "$(find source -mindepth 1 -maxdepth 1 | wc -l)" -eq 1 ] && [ -d "$(find source -mindepth 1 -maxdepth 1)" ]; then
      mv source/* source/.inner
      mv source/.inner/* source/
      rmdir source/.inner
    fi
    runHook postUnpack
  '';

  sourceRoot = "source";

  winAppInstall = ''
    mkdir -p "$WINEPREFIX/${appDir}"
    cp -a ./. "$WINEPREFIX/${appDir}/"
    test -f "$WINEPREFIX/${appDir}/tourline5.exe"
    test -f "$WINEPREFIX/${appDir}/gt5.exe"

    sys32="$WINEPREFIX/drive_c/windows/system32"
    for dll in d3d12 d3d12core; do
      install -m644 "${protonD3d}/lib/wine/vkd3d-proton/x86_64-windows/$dll.dll" "$sys32/$dll.dll"
    done
    for dll in dxgi d3d11 d3d10core; do
      install -m644 "${protonD3d}/lib/wine/dxvk/x86_64-windows/$dll.dll" "$sys32/$dll.dll"
    done
    wineserver -w
  '';

  winAppRun = ''
    ulimit -c 0
    export WINEDLLOVERRIDES="d3d12,d3d12core,dxgi,d3d11,d3d10core=n,b;''${WINEDLLOVERRIDES:-}"
    export WINEDEBUG="''${WINEDEBUG:--all}"
    export WINEFSYNC="''${WINEFSYNC:-1}"
    export GLIBC_TUNABLES="''${GLIBC_TUNABLES:-glibc.pthread.rseq=0}"
    export MESA_SHADER_CACHE_DIR="''${MESA_SHADER_CACHE_DIR:-$HOME/.cache/project-tourline-5/mesa-cache}"
    export VKD3D_SHADER_CACHE_PATH="''${VKD3D_SHADER_CACHE_PATH:-$HOME/.cache/project-tourline-5/vkd3d-cache}"
    export DXVK_STATE_CACHE_PATH="''${DXVK_STATE_CACHE_PATH:-$HOME/.cache/project-tourline-5/dxvk-cache}"
    mkdir -p "$MESA_SHADER_CACHE_DIR" "$VKD3D_SHADER_CACHE_PATH" "$DXVK_STATE_CACHE_PATH"

    for dll in d3d12.dll d3d12core.dll dxgi.dll d3d11.dll; do
      if [ ! -e "$WINEPREFIX/drive_c/windows/system32/$dll" ]; then
        echo "project-tourline-5-windows: $dll missing from the prefix (vkd3d-proton/DXVK). Rebuild with WA_CLEAN_APP=1." >&2
        exit 1
      fi
    done

    cd "$WINEPREFIX/${appDir}"
    # tourline5.exe runs first-time disc setup; pass args through. Direct
    # engine: PROJECT_TOURLINE5_ENGINE=gt5.exe|gt5_211.exe
    exe="''${PROJECT_TOURLINE5_ENGINE:-tourline5.exe}"
    exec "$WINE" "$WINEPREFIX/${appDir}/$exe" "''${ARGS[@]}"
  '';

  installPhase = ''
    runHook preInstall
    mv $out/bin/.launcher $out/bin/${pname}
    runHook postInstall
  '';

  desktopItems = [
    (makeDesktopItem {
      name = pname;
      exec = pname;
      desktopName = "Project Tourline 5";
      genericName = "Gran Turismo 5 PC port";
      comment = "GT5 static recompilation (Windows player via Wine/Proton D3D12)";
      categories = [
        "Game"
        "Simulation"
      ];
    })
  ];

  passthru.updateScript = writeShellApplication {
    name = "update-project-tourline-5-windows";
    runtimeInputs = [
      coreutils
      curl
      git
      gnused
      jq
      nix
      nixfmt
    ];
    text = ''
      exec bash ${./update.sh} "$@"
    '';
  };

  meta = {
    description = "Project Tourline 5 Windows player (v${version}), run through Wine with Proton's D3D12 stack";
    longDescription = ''
      Packages the official Windows x64 player ZIP from
      mathewdouglas/Project-Tourline-5 and runs tourline5.exe (or gt5.exe)
      under Wine. Direct3D 12 goes through Proton-GE's vkd3d-proton and DXVK
      DLLs installed into the prefix.

      You still need your own US disc dump (BCUS98114). First launch follows
      upstream setup (RPCS3 unpack of the disc update). Storage defaults to
      ~/.local/share/project-tourline-5 via the Wine LocalAppData mapping.

      Upstream does not publish a MinGW-friendly host; this variant uses their
      MSVC release binaries rather than a source cross-compile.
    '';
    homepage = "https://github.com/mathewdouglas/Project-Tourline-5";
    changelog = "https://github.com/mathewdouglas/Project-Tourline-5/releases/tag/v${version}";
    license = lib.licenses.mit;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    mainProgram = pname;
    platforms = [ "x86_64-linux" ];
  };
}
