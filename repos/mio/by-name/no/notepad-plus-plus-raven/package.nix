{
  lib,
  stdenv,
  pkgs,
  raven,
  pkgsCross,
  wineWow64Packages,
  copyDesktopItems,
  makeDesktopItem,
  writeShellScriptBin,
  testers,
}:

let
  pname = "notepad-plus-plus-raven";
  notepadppWindows = pkgs.callPackage ../notepad-plus-plus/windows.nix {
    inherit pkgsCross;
    # Raven's UCRT supports wide-argument startup via __p___wargv.
    mingwStdenv = pkgsCross.mingw-ucrt-x86_64.stdenv;
    wine = wineWow64Packages.full;
  };
  inherit (notepadppWindows) version;

  launcher = writeShellScriptBin pname ''
    set -euo pipefail
    export RAVEN_PREFIX="''${RAVEN_PREFIX:-''${XDG_DATA_HOME:-$HOME/.local/share}/notepad-plus-plus-raven/prefix}"
    appdir="$RAVEN_PREFIX/drive_c/Program Files/Notepad++"
    marker="$RAVEN_PREFIX/.notepadpp-installed"
    app="$appdir/notepad++.exe"

    if [ "$(cat "$marker" 2>/dev/null || true)" != ${notepadppWindows} ] || [ ! -f "$app" ]; then
      mkdir -p "$appdir"
      echo "Staging Notepad++ into $RAVEN_PREFIX..."
      chmod -R u+rwX "$appdir"
      cp -a ${notepadppWindows}/. "$appdir/"
      chmod -R u+rwX "$appdir"
      printf '%s\n' ${notepadppWindows} > "$marker"
    fi

    desktop_flag=--desktop=x11
    if [ -n "''${WAYLAND_DISPLAY:-}" ]; then
      desktop_flag=--desktop=wayland
    elif [ -z "''${DISPLAY:-}" ]; then
      echo "notepad-plus-plus-raven: need WAYLAND_DISPLAY or DISPLAY" >&2
      exit 1
    fi

    exec ${lib.getExe raven} --run-process --execution=native --stdio=inherit \
      "$desktop_flag" "$app" -- "$@"
  '';
in
stdenv.mkDerivation (finalAttrs: {
  inherit pname version;

  dontUnpack = true;
  dontConfigure = true;
  dontBuild = true;

  nativeBuildInputs = [ copyDesktopItems ];

  installPhase = ''
    runHook preInstall
    mkdir -p $out/bin
    cp ${launcher}/bin/${pname} $out/bin/${pname}
    runHook postInstall
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "Notepad++-Raven";
      exec = pname;
      desktopName = "Notepad++ (Raven)";
      genericName = "Text Editor";
      mimeTypes = [ "text/plain" ];
      categories = [
        "Utility"
        "TextEditor"
      ];
    })
  ];

  passthru.tests.nixos = testers.runNixOSTest (
    import ./test.nix {
      notepad-plus-plus-raven = finalAttrs.finalPackage;
      inherit notepadppWindows;
      nixpkgsPath = pkgs.path;
    }
  );

  meta = with lib; {
    mainProgram = pname;
    homepage = "https://notepad-plus-plus.org/";
    description = "Notepad++ (MinGW UCRT source build, run with Raven)";
    longDescription = ''
      Cross-compiles Notepad++ from source with MinGW-w64 and UCRT, stages it into
      a Raven prefix, and launches it with Raven. Override the prefix with
      RAVEN_PREFIX.
    '';
    license = licenses.gpl3Plus;
    maintainers = [ "maydayv7" ];
    platforms = [ "x86_64-linux" ];
  };
})
