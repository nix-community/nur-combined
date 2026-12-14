{
  lib,
  stdenv,
  fetchurl,
  coreutils,
  unzip,
  writeShellApplication,
  wineWow64Packages,
  gcenx-wine-staging,
  rygt-windows-runtime,
}:

let
  wine = if stdenv.hostPlatform.isDarwin then gcenx-wine-staging else wineWow64Packages.full;

  # The upstream release supplies the MSVC-built renderer, launcher and tools.
  # The MinGW converter and runtime below are cross-compiled from source.
  bundle = fetchurl {
    url = "https://github.com/RyGT-Team/RyGT/releases/download/rygt-2026-12-03/RyGT-2026-12-03.zip";
    hash = "sha256-HMYSuCD1BiL42MybZbajhyb9+4L5d4hff8xqzGcCXqg=";
  };

  launcher = writeShellApplication {
    name = "rygt-wine";
    runtimeInputs = [ coreutils ];
    text = ''
      state_root="''${XDG_DATA_HOME:-$HOME/.local/share}/rygt-wine"
      state="$state_root/@version@"
      if [ ! -d "$state" ]; then
        mkdir -p "$state_root"
        staging="$(mktemp -d "$state_root/.install.XXXXXXXX")"
        trap 'rm -rf -- "$staging"' EXIT
        cp -R @out@/share/rygt-wine/. "$staging/"
        chmod -R u+w "$staging"
        mv -T --no-clobber "$staging" "$state"
      fi

      cd "$state"
      if [ "''${1:-}" = --prepare ]; then
        printf '%s\n' "$PWD/RyGTLauncher.exe"
        exit 0
      fi
      export WINEPREFIX="''${WINEPREFIX:-$state/wine-prefix}"
      exec ${wine}/bin/wine ./RyGTLauncher.exe "$@"
    '';
  };
in
stdenv.mkDerivation {
  pname = "rygt-wine";
  inherit (rygt-windows-runtime) version;
  src = bundle;
  nativeBuildInputs = [ unzip ];
  dontBuild = true;
  dontStrip = true;

  installPhase = ''
    runHook preInstall
    root="$out/share/rygt-wine"
    mkdir -p "$root"
    cp -R ./. "$root/"
    test -f "$root/RyGTLauncher.exe"
    test -f "$root/libs/libSceVideoOut.prx"

    runtime=${rygt-windows-runtime}
    for prx in "$runtime"/lib/rygt/*.prx; do
      case "''${prx##*/}" in
        libSceVideoOut.prx|libSceAjm.prx|libSceNgs2.prx|libSceAudio3d.prx|libSceZlib.prx|libSceDiscMap.prx|libSceScreenShot.prx|libSceNpAuth.prx)
          # Keep the renderer and the HLE libraries built with it.
          continue
          ;;
      esac
      install -m755 "$prx" "$root/libs/"
    done
    install -m755 "$runtime/bin/ryty.exe" "$root/converter/"
    install -m755 "$runtime/bin/ryty-wheel-probe.exe" "$root/tools/"
    install -m755 "$runtime"/bin/*.dll "$root/"
    install -m755 "$runtime"/bin/*.dll "$root/converter/"

    install -Dm755 ${lib.getExe launcher} "$out/bin/rygt-wine"
    substituteInPlace "$out/bin/rygt-wine" --replace-fail @out@ "$out" --replace-fail @version@ "$version"
    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    export XDG_DATA_HOME="$TMPDIR/rygt-data"
    executable="$("$out/bin/rygt-wine" --prepare)"
    test -f "$executable"
    test -w "$executable"
    test -f "$(dirname "$executable")/converter/ryty.exe"
    test "$("$out/bin/rygt-wine" --prepare)" = "$executable"
    runHook postInstallCheck
  '';

  meta = {
    description = "RyGT Windows launcher and renderer with cross-compiled runtime, run with Wine or Steam Proton";
    inherit (rygt-windows-runtime.meta) homepage license;
    mainProgram = "rygt-wine";
    platforms = [
      "x86_64-linux"
      "x86_64-darwin"
      "aarch64-darwin"
    ];
  };
}
