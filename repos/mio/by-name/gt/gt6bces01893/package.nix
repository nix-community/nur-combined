{
  lib,
  fetchurl,
  fetchurlAria2,
  runCommandLocal,
  unar,
  findutils,
  python3,
}:

let
  archive = fetchurlAria2 {
    name = "GAMES.rar";
    url = "https://archive.org/download/games_20250203/Gran%20Turismo%206%20PS3/GAMES.rar";
    hash = "sha256-aT57u2tsiM4s+H8+S+7UhawylUnnkvgbB3bdGa9AAPw=";
  };

  updatePkg = fetchurl {
    name = "gt6-01.22-update.pkg";
    url = "https://archive.org/download/Gran_Turismo_6_Update_Files/EP9001-BCES01893_00-0000000000000000-A0122-V0100-PE.pkg";
    hash = "sha256-7s4af1OMJzgq5nLho/PM6W5CNeOpWHf0f78b1pBXFxQ=";
  };

  pkgExtract = fetchurl {
    name = "pkg_extract.py";
    url = "https://raw.githubusercontent.com/sp00nznet/ps3recomp/master/tools/pkg_extract.py";
    hash = "sha256-7PTBq8bgzn2Izv9XkqNMzNmyPKN2NNUElofYBc65EEo=";
  };

  python = python3.withPackages (ps: [ ps.pycryptodome ]);
in
runCommandLocal "gt6bces01893"
  {
    nativeBuildInputs = [
      findutils
      unar
      python
    ];
  }
  ''
    extractDir="$TMPDIR/gt6"
    mkdir -p "$extractDir"
    unar -q -f -o "$extractDir" ${lib.escapeShellArg (toString archive)}
    gameDir="$(find "$extractDir" -type d -name PS3_GAME -print -quit)"
    if [ -z "$gameDir" ]; then
      echo "gt6bces01893: archive contains no PS3_GAME directory" >&2
      exit 1
    fi
    gameRoot="$(dirname "$gameDir")"
    mkdir -p "$out"
    cp -a "$gameRoot"/. "$out"/
    test -f "$out/PS3_GAME/PARAM.SFO" || { echo "gt6bces01893: missing PARAM.SFO" >&2; exit 1; }
    test -f "$out/PS3_GAME/USRDIR/EMAIN.SELF" || { echo "gt6bces01893: missing EMAIN.SELF" >&2; exit 1; }

    updDir="$TMPDIR/gt6upd"
    mkdir -p "$updDir"
    python ${lib.escapeShellArg (toString pkgExtract)} ${lib.escapeShellArg (toString updatePkg)} "$updDir" >/dev/null
    updSelf="$(find "$updDir" -type f -path '*/TPPS-01.22/EMAIN.SELF' -print -quit)"
    if [ -z "$updSelf" ]; then
      echo "gt6bces01893: 1.22 update contains no TPPS-01.22/EMAIN.SELF" >&2
      exit 1
    fi
    cp -f "$updSelf" "$out/PS3_GAME/USRDIR/EMAIN.SELF"

    # FAT32 dumps split files over 4 GiB as .66600, .66601, ...; the port and
    # RPCS3 open a single GT.VOL. Merge in place (same total size).
    usrdir="$out/PS3_GAME/USRDIR"
    if [ -f "$usrdir/GT.VOL.66600" ]; then
      echo "gt6bces01893: merging GT.VOL.666xx -> GT.VOL"
      cat "$usrdir"/GT.VOL.6660[0-9] > "$usrdir/GT.VOL"
      rm -f "$usrdir"/GT.VOL.6660[0-9]
    fi
    test -f "$usrdir/GT.VOL" || {
      echo "gt6bces01893: missing GT.VOL after merge" >&2
      exit 1
    }
  ''
