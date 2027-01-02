# shellcheck shell=bash
# Put IMAGE on the ESP, signed if there is a key. This runs at activation, because
# the private key must stay out of the Nix store.

fail() {
  echo "alpine-recovery: $*" >&2
  exit 1
}

is_intact() {
  if [[ -n $key ]]; then
    sbverify --cert "$cert" "$installed" &>/dev/null
  else
    cmp -s -- "$image" "$installed"
  fi
}

is_current() {
  [[ -e $installed && -e $stamp && $(<"$stamp") == "$wanted" ]] && is_intact
}

# The old image stays in place until the new one is complete.
check_space() {
  local size needed available
  size=$(stat -c %s -- "$image")
  needed=$((size + 1048576))
  available=$(df -B1 --output=avail -- "$dir" | tail -n 1)
  [[ $available -ge $needed ]] ||
    fail "not enough space on $esp: $needed bytes needed, $available available"
}

write_image() {
  if [[ -n $key ]]; then
    sbsign --key "$key" --cert "$cert" --output "$work/signed.efi" "$image"
    sbverify --cert "$cert" "$work/signed.efi" >/dev/null
    cp -- "$work/signed.efi" "$partial"
  else
    # Files in the store are read-only, which FAT would record.
    cp --no-preserve=mode -- "$image" "$partial"
  fi
  sync -- "$partial"
  mv -f -- "$partial" "$installed"
  echo "$wanted" >"$stamp"
  sync -f -- "$installed"
}

if [[ $# -ne 2 && $# -ne 4 ]]; then
  echo "usage: alpine-recovery-install IMAGE ESP [KEY CERT]" >&2
  exit 2
fi
image=$(realpath -- "$1")
esp=$2
key=${3-}
cert=${4-}

dir=$esp/EFI/Linux
installed=$dir/alpine-recovery.efi
partial=$dir/.alpine-recovery.efi.tmp
stamp=$dir/alpine-recovery.stamp

# The image's store path identifies its contents.
wanted="$image unsigned"
if [[ -n $key ]]; then
  wanted="$image $(sha256sum <"$cert" | cut -d ' ' -f 1)"
fi

work=$(mktemp -d)
trap 'rm -rf -- "$work"; rm -f -- "$partial"' EXIT
mkdir -p -- "$dir"
# Left behind if an earlier run was interrupted.
rm -f -- "$partial"

if is_current; then
  exit 0
fi
check_space
echo "Installing the Alpine recovery image..."
write_image
