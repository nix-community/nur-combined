# Every package on the Extended ISO, except firmware that is not used.
#
# This is a fixed-output derivation, so its path depends only on the hash. A
# nixpkgs update rebuilds the image from it without downloading the packages
# again, and choosing other packages for the image does not change the hash.
#
# Most of the ISO is firmware, so only the parts with the packages are
# downloaded: first the directory, at the start of the ISO, then the blocks of
# the files. They go to the same offsets of a sparse file, which bsdtar reads
# like the whole ISO.
{
  lib,
  runCommand,
  cacert,
  curl,
  libarchive,
  xorriso,
  iso,
}:
runCommand "alpine-recovery-apks-${iso.version}"
{
  nativeBuildInputs = [
    cacert
    curl
    libarchive
    xorriso
  ];
  impureEnvVars = lib.fetchers.proxyImpureEnvVars;
  outputHashMode = "recursive";
  outputHash = "sha256-72D6/jhJAdE5VD3SCOWaap0jMtPX7WAcsoh07sqW2N0=";
  passthru = {
    inherit iso;
    inherit (iso) version branch;
  };
}
''
  url=${lib.escapeShellArg iso.url}

  # Copies the bytes from $1 to $2, inclusive, to the same place in the file.
  # A server without range requests would send the whole ISO, which
  # --max-filesize refuses.
  fetch() {
    echo "downloading bytes $1-$2"
    status=$(curl --fail --location --silent --show-error --retry 3 \
      --max-filesize $(($2 - $1 + 1)) --range "$1-$2" \
      --write-out '%{http_code}' --dump-header headers --output part "$url") || true
    if [ "$status" = 200 ]; then
      echo "alpine-recovery: the server of $url does not support range requests" >&2
      exit 1
    elif [ "$status" != 206 ] || [ "$(stat -c %s part)" != $(($2 - $1 + 1)) ]; then
      echo "alpine-recovery: cannot download bytes $1-$2 of $url (HTTP status $status)" >&2
      exit 1
    fi
    dd if=part of=alpine.iso bs=1M seek="$1" oflag=seek_bytes conv=notrunc status=none
  }

  fetch 0 $((4 * 1024 * 1024 - 1))
  # xorriso fails if the file is shorter than the ISO.
  size=$(sed -n 's|^content-range: bytes .*/\([0-9]*\)\r*$|\1|Ip' headers | tail -n 1)
  truncate -s "$size" alpine.iso

  # Prints lines like "File data lba:  0 , 949 , 27 , 53497 , '/apks/...'",
  # with the first block and the number of blocks in the second and third
  # fields. Files less than 1 MiB apart are downloaded together.
  xorriso -indev alpine.iso -find /apks/x86_64 -type f \
    -not -name 'linux-firmware-*' -or -name 'linux-firmware-rtl_nic-*' \
    -exec report_lba > files
  awk -F, '/^File data lba:/ { print $2 + 0, $3 + 0 }' files | sort -n | awk '
    function flush() { if (end) printf "%d %d\n", start * 2048, end * 2048 - 1 }
    !end || $1 > end + 512 { flush(); start = $1 }
    { end = $1 + $2 }
    END { flush() }
  ' > ranges
  while read -r first last; do
    fetch "$first" "$last"
  done < ranges

  mkdir iso
  bsdtar -xf alpine.iso -C iso --exclude '*/linux-firmware-*' apks/x86_64
  chmod -R u+w iso
  bsdtar -xf alpine.iso -C iso 'apks/x86_64/linux-firmware-rtl_nic-*'

  # If the directory did not fit in the first download, files are missing.
  bsdtar -xOf iso/apks/x86_64/APKINDEX.tar.gz APKINDEX |
    awk -F: '$1 == "P" { name = $2 } $1 == "V" { print name "-" $2 ".apk" }' |
    while read -r package; do
      case $package in
        linux-firmware-rtl_nic-*) ;;
        linux-firmware-*) continue ;;
      esac
      if [ ! -s "iso/apks/x86_64/$package" ]; then
        echo "alpine-recovery: $package is missing from the download" >&2
        exit 1
      fi
    done

  mkdir -p $out/x86_64
  cp iso/apks/x86_64/{APKINDEX.tar.gz,*.apk} $out/x86_64/
  chmod 644 $out/x86_64/*
''
