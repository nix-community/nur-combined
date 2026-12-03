{
  lib,
  stdenv,
  makeDesktopItem,
  symlinkJoin,
  zenity,
  fetchurl,
  runCommand,
  wineWow64Packages,
  zstd,
  pkgsCross,
  fetchFromGitHub,
  gnused,
  nix,
  nix-update,
  writeShellApplication,
}:

let
  mingw = pkgsCross.mingw-msvcrt-x86_64;
  windows = mingw.rustPlatform.buildRustPackage (finalAttrs: {
    pname = "mandy";
    version = "0.1.0-unstable-2026-12-03";

    src = fetchFromGitHub {
      owner = "ProjectLeonida";
      repo = "mandy";
      rev = "516c9eaabfd9134ef971a9446d6b9fae715e1231";
      hash = "sha256-FASU2adFNcApVxGeGp3V7gr14qXu+N9jYURTlavHToA=";
    };

    cargoRoot = "d3d12";
    buildAndTestSubdir = finalAttrs.cargoRoot;
    cargoHash = "sha256-DtJfNpcvzZlqMwG7O7JYXzZB95uF3j6iakSUxVzLaDY=";
    buildType = "play";
    cargoBuildFlags = [
      "-p"
      "leonida"
    ];
    buildFeatures = [ "diagnostics" ];
    doCheck = false; # The test binaries target Windows.

    passthru.updateScript = writeShellApplication {
      name = "update-mandy";
      runtimeInputs = [
        gnused
        nix
        nix-update
      ];
      text = ''
        nix-update --flake --version=branch=main mandy
        # Mandy has no release tags. Use the runtime workspace version as the base.
        sed -i 's/^\([[:space:]]*version = "\)0-unstable-/\10.1.0-unstable-/' by-name/ma/mandy/package.nix
      '';
    };

    meta = {
      description = "Direct3D 12 runtime for running Xbox games on Windows";
      homepage = "https://github.com/ProjectLeonida/mandy";
      license = lib.licenses.gpl3Plus;
      mainProgram = "leonida.exe";
      platforms = [ "x86_64-windows" ];
    };
  });

  desktopItem = makeDesktopItem {
    name = "mandy";
    desktopName = "Mandy";
    exec = "mandy";
    icon = "applications-games";
    categories = [
      "Game"
      "Emulator"
    ];
  };

  # Match the release selected by upstream's scripts/fetch_vkd3d_proton.py.
  vkd3dArchive = fetchurl {
    url = "https://github.com/HansKristian-Work/vkd3d-proton/releases/download/v3.1/vkd3d-proton-3.1.tar.zst";
    hash = "sha256-uF6oIZtxCTo5JJE916rmFyMz3AwGmYPtUQgW1n8CEgs=";
  };

  vkd3d = runCommand "mandy-vkd3d-proton" { nativeBuildInputs = [ zstd ]; } ''
    mkdir -p "$out"
    tar --zstd -xf ${vkd3dArchive} -C "$out" --strip-components=2 \
      vkd3d-proton-3.1/x64/d3d12.dll vkd3d-proton-3.1/x64/d3d12core.dll
    echo "VKD3D-Proton 3.1 (https://github.com/HansKristian-Work/vkd3d-proton/tree/v3.1)" > "$out/SOURCE.txt"
  '';

  launcher = writeShellApplication {
    name = "mandy";
    runtimeInputs = [
      wineWow64Packages.full
      zenity
    ];
    text = ''
      if [[ $# -eq 0 ]]; then
        game=$(zenity --file-selection --title="Mandy — Select your game executable" \
          --file-filter="Game executable | game_scarlett_master.exe") || exit 0
        set -- "$game"
      fi

      export LEONIDA_RUNTIME="''${LEONIDA_RUNTIME:-${windows}/bin/leonida.exe}"
      export LEONIDA_VKD3D="''${LEONIDA_VKD3D:-${vkd3d}}"
      exec bash ${windows.src}/scripts/play-linux.sh "$@"
    '';
  };

in
if stdenv.hostPlatform.system != "x86_64-linux" then
  windows
else
  symlinkJoin {
    pname = "mandy";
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
      mainProgram = "mandy";
      platforms = [ "x86_64-linux" ];
    };
  }
