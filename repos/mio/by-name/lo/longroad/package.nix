{
  lib,
  stdenv,
  pkgs,
  fetchFromGitHub,
  nix,
  nix-update,
  pkgsCross,
  python3,
  wineWow64Packages,
  writeShellApplication,
}:

let
  mingw = pkgsCross.mingw-msvcrt-x86_64;
  isLinux = stdenv.hostPlatform.isLinux;
  myLib = import ../../../lib { inherit pkgs; };
  inherit (myLib) mkWindowsAppNoCC;
  wine = wineWow64Packages.full;

  longroadWindows = mingw.rustPlatform.buildRustPackage {
    pname = "longroad";
    version = "0.1.0-unstable-2026-12-03";

    src = fetchFromGitHub {
      owner = "Lesloo";
      repo = "longroad";
      rev = "b2928482dc736ea0405263b606e14a9f107d7630";
      hash = "sha256-kFWXDHAhwVazYChL67Yre04KeKsFasjrPuV9Y3lbyAg=";
    };

    cargoHash = "sha256-n/GdUjzjmg2EzljrlkZdPes/z3WlY5IvfTZ7jXjQNJk=";
    cargoBuildFlags = [
      "-p"
      "longroad"
    ];
    buildFeatures = [ "mimalloc" ];

    # Mimalloc uses GCC's emulated thread-local storage. Rust links with
    # -nodefaultlibs, so supply the MinGW threading runtime explicitly.
    RUSTFLAGS = lib.concatMapStringsSep " " (arg: "-C link-arg=${arg}") [
      "${mingw.windows.mcfgthreads}/lib/libmcfgthread.a"
      "-l:libssp.a"
      "-lntdll"
      "-lkernel32"
      "-ladvapi32"
      "-lmsvcrt"
    ];

    doCheck = false; # Cargo's test executables target Windows.

    passthru.updateScript = writeShellApplication {
      name = "update-longroad";
      runtimeInputs = [
        nix
        nix-update
        python3
      ];
      text = ''
        nix-update --flake --version=branch=main longroad.windowsBuild "$@"
        source_path=$(nix build .#longroad.windowsBuild.src --no-link --print-out-paths)
        python3 - "$source_path/Cargo.toml" <<'PY'
        import pathlib
        import re
        import sys
        import tomllib

        with open(sys.argv[1], "rb") as manifest:
            base = tomllib.load(manifest)["workspace"]["package"]["version"]

        package = pathlib.Path("by-name/lo/longroad/package.nix")
        original = package.read_text()
        updated = re.sub(
            r'(?m)^    version = "[^"]*-unstable-(\d{4}-\d{2}-\d{2})";$',
            lambda match: f'    version = "{base}-unstable-{match[1]}";',
            original,
        )
        if updated != original:
            package.write_text(updated)
        PY
      '';
    };

    meta = {
      description = "Direct3D 12 compatibility runtime for Xbox Series titles";
      longDescription = ''
        Cross-compiles Longroad for 64-bit Windows with MinGW. This build uses
        the system Direct3D 12 runtime; upstream's side-by-side Agility SDK
        loading requires its MSVC build.
      '';
      homepage = "https://github.com/Lesloo/longroad";
      license = lib.licenses.gpl3Plus;
      mainProgram = "longroad.exe";
      platforms = [ "x86_64-windows" ];
    };
  };

  linux = mkWindowsAppNoCC {
    pname = "longroad";
    inherit wine;
    version = longroadWindows.version;
    wineArch = "win64";
    enableMonoBootPrompt = false;
    src = longroadWindows;
    dontUnpack = true;
    passthru = {
      windowsBuild = longroadWindows;
      updateScript = longroadWindows.passthru.updateScript;
    };
    meta = {
      description = "Direct3D 12 compatibility runtime for Xbox Series titles, run through Wine";
      longDescription = ''
        Runs the Windows Longroad build through Wine's Direct3D 12 to Vulkan
        translation layer. AMD unified-memory support requires Longroad-side
        integration with RADV's private xmem API and is not enabled by this
        launcher yet.
      '';
      homepage = "https://github.com/Lesloo/longroad";
      license = lib.licenses.gpl3Plus;
      mainProgram = "longroad";
      platforms = [ "x86_64-linux" ];
    };
    winAppInstall = ''
      mkdir -p "$WINEPREFIX/drive_c/Program Files/Longroad"
      cp ${longroadWindows}/bin/longroad.exe "$WINEPREFIX/drive_c/Program Files/Longroad/longroad.exe"
    '';
    winAppRun = ''
      cd "$WINEPREFIX/drive_c/Program Files/Longroad"
      exec "$WINE" "$WINEPREFIX/drive_c/Program Files/Longroad/longroad.exe" "''${ARGS[@]}"
    '';
    installPhase = ''
      runHook preInstall
      mv "$out/bin/.launcher" "$out/bin/longroad"
      runHook postInstall
    '';
  };
in
if isLinux then linux else longroadWindows
