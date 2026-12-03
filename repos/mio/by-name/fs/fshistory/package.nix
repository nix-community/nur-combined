{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchurl,
  SDL2,
  python3,
  p7zip,
}:

let
  fs1Archive = fetchurl {
    url = "https://archive.org/download/msdos_Microsoft_Flight_Simulator_v1.0_1982/Microsoft_Flight_Simulator_v1.0_1982.zip";
    hash = "sha256-2krmLcWfLW7T0hFjmbpz4O0z+gAED96F5IhCYKWpkAU=";
  };
  fs2Archive = fetchurl {
    url = "https://archive.org/download/000307-MicrosoftFlightSimulator20/000307_ms_flight_simulator_2.7z";
    hash = "sha256-YvP9eBijWphPtf41MAV07Ftess5n6QnsgAiNUIfGj2s=";
  };
  fs3Archive = fetchurl {
    url = "https://archive.org/download/msdos_Microsoft_Flight_Simulator_v3.0_1988/Microsoft_Flight_Simulator_v3.0_1988.zip";
    hash = "sha256-8uzzDuLc8Uyg726Q/wC+HT2jVpW6Db/CkLPorMSz6y8=";
  };
  fs4Archive = fetchurl {
    url = "https://archive.org/download/microsoft-flight-simulator-v-4.0b-1989-microsoft/Microsoft%20Flight%20Simulator%20v4.0b%20%281989%29%28Microsoft%29%20%5BIMA%5D%5B360k%5D%5B%21%5D.zip";
    hash = "sha256-9RgoDD9cV9TnC/5hEulDE3BDC74JyTKUCMck/x4nlHo=";
  };
in
stdenv.mkDerivation {
  pname = "fshistory";
  version = "0-unstable-2025-06-28";

  src = fetchFromGitHub {
    owner = "s-macke";
    repo = "FSHistory";
    rev = "7dc1ac37b8ea49d7370590fbb4225db01a8bcfec";
    hash = "sha256-ltd03nVzScp+XRoUFL2EsAiW62BmyUV8tPIthtbt25A=";
  };

  patches = [
    ./support-360k-floppies.patch
    ./native-version-selection.patch
    ./quiet-dos-write-logging.patch
  ];

  nativeBuildInputs = [
    python3
    p7zip
  ];
  buildInputs = [ SDL2 ];

  # The upstream all target also decompresses unlicensed game data. Build only
  # the MIT licensed emulator, then repack each archived game version below.
  dontConfigure = true;
  makeFlags = [ "CC=${stdenv.cc.targetPrefix}cc" ];
  buildPhase = ''
    runHook preBuild
    make fshistory $makeFlags
    ${python3}/bin/python ${./prepare-game-data.py} \
      --fs1 ${fs1Archive} \
      --fs2 ${fs2Archive} \
      --fs3 ${fs3Archive} \
      --fs4 ${fs4Archive} \
      --out "$PWD/nix-game-data"
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    install -Dm755 fshistory "$out/libexec/fshistory"
    mkdir -p "$out/bin" "$out/share/fshistory/data"
    install -m644 nix-game-data/*.fs "$out/share/fshistory/data/"
    cat > "$out/bin/fshistory" <<'EOF_SCRIPT'
    #!${stdenv.shell}
    version="''${1:-''${FSHISTORY_VERSION:-4}}"
    if [ "$#" -gt 0 ]; then
      shift
    fi
    case "$version" in
      1|2|3|4) ;;
      *) echo "Usage: fshistory [1|2|3|4]" >&2; exit 2 ;;
    esac
    if [ -n "''${FSHISTORY_DATA_DIR:-}" ]; then
      data_dir="$FSHISTORY_DATA_DIR"
    else
      data_home="''${XDG_DATA_HOME:-''${HOME:?HOME must be set or FSHISTORY_DATA_DIR provided}/.local/share}"
      data_dir="$data_home/fshistory"
      mkdir -p "$data_dir/data"
      if [ ! -e "$data_dir/data/fs$version.fs" ]; then
        cp "${placeholder "out"}/share/fshistory/data/fs$version.fs" "$data_dir/data/fs$version.fs"
      fi
    fi
    if [ ! -f "$data_dir/data/fs$version.fs" ]; then
      echo "FSHistory version $version needs $data_dir/data/fs$version.fs." >&2
      exit 1
    fi
    cd "$data_dir"
    exec "${placeholder "out"}/libexec/fshistory" "$version" "$@"
    EOF_SCRIPT
    chmod +x "$out/bin/fshistory"

    runHook postInstall
  '';

  meta = {
    description = "Native FSHistory build for Microsoft Flight Simulator versions 1 through 4";
    homepage = "https://github.com/s-macke/FSHistory";
    # The emulator is MIT licensed; the included historical game data is not.
    license = lib.licenses.unfree;
    mainProgram = "fshistory";
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
  };
}
