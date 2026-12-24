# shellcheck shell=busybox
# Sourced by nixos-unlock, nixos-mount and discard-hibernation.
#
# These are generated from the NixOS configuration, in the usual crypttab and
# fstab formats. They are not named /etc/crypttab and /etc/fstab because those
# describe the running system, so "mount -a" would mount NixOS over it.
crypttab=/etc/nixos-crypttab
fstab=/etc/nixos-fstab

warn() { echo "${0##*/}: warning: $*" >&2; }
fail() {
  echo "${0##*/}: $*" >&2
  exit 1
}

# Print the partition whose uevent file has the given line. OPTIONS are for
# grep.
find_partition() { # LINE [OPTIONS]
  for uevent in /sys/class/block/*/uevent; do
    # shellcheck disable=SC2086
    if grep -qxF $2 -e "$1" "$uevent"; then
      name=${uevent%/uevent}
      echo "/dev/${name##*/}"
      return 0
    fi
  done
  return 1
}

# The links in /dev/disk do not cover volumes that were just unlocked.
resolve() {
  case $1 in
    /dev/disk/by-partuuid/*) find_partition "PARTUUID=${1##*/}" -i ;;
    /dev/disk/by-partlabel/*) find_partition "PARTNAME=${1##*/}" ;;
    /dev/disk/by-uuid/*) findfs "UUID=${1##*/}" 2>/dev/null ;;
    /dev/disk/by-label/*) findfs "LABEL=${1##*/}" 2>/dev/null ;;
    *) [ -b "$1" ] && echo "$1" ;;
  esac
}

# Whether the image knows any LUKS volumes.
has_volumes() {
  grep -q '^[^#[:space:]]' "$crypttab" 2>/dev/null
}

# Unlock the LUKS volume with the given name, or all of them. Fails if any stays
# locked.
# The files are read on descriptor 3, so that stdin stays on the terminal.
unlock() {
  local name device node tries password= status=0
  while read -r name device _ <&3; do
    case $name in "" | "#"*) continue ;; esac
    [ -z "$1" ] || [ "$name" = "$1" ] || continue
    if [ -b "/dev/mapper/$name" ]; then
      echo "$name is already unlocked"
      continue
    fi
    if ! node=$(resolve "$device"); then
      warn "$name: $device not found"
      status=1
      continue
    fi
    # By hand, under another name.
    if [ -n "$(ls "/sys/class/block/${node##*/}/holders")" ]; then
      echo "$name ($node) is already unlocked"
      continue
    fi

    echo "Unlocking $name ($node)"
    # The disks often share a password, so try the last one first.
    if [ -n "$password" ] &&
      printf %s "$password" | cryptsetup open --key-file - "$node" "$name" 2>/dev/null; then
      continue
    fi
    tries=0
    until [ "$tries" -ge 3 ]; do
      tries=$((tries + 1))
      printf 'Password for %s (empty to skip): ' "$name"
      IFS= read -rs password || password=
      echo
      [ -n "$password" ] || break
      printf %s "$password" | cryptsetup open --key-file - "$node" "$name" && break
    done
    if ! [ -b "/dev/mapper/$name" ]; then
      warn "$name is still locked"
      status=1
    fi
  done 3<"$crypttab"
  return $status
}
