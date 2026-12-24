# Puts the recovery image on the ESP, signed if there is a key. This runs at activation
# time, because the private key must stay out of the Nix store.
{
  lib,
  coreutils,
  diffutils,
  sbsigntool,
  writeShellApplication,
  writeShellScript,
}:
rec {
  installer = writeShellApplication {
    name = "alpine-recovery-install";
    runtimeInputs = [
      coreutils
      diffutils
      sbsigntool
    ];
    text = ''
      if [ $# -ne 2 ] && [ $# -ne 4 ]; then
        echo "usage: alpine-recovery-install IMAGE ESP [KEY CERT]" >&2
        exit 2
      fi
      image=$(realpath -- "$1")
      esp=$2
      key=''${3:-}
      cert=''${4:-}
      dir=$esp/EFI/Linux
      dst=$dir/alpine-recovery.efi
      tmp=$dir/.alpine-recovery.efi.tmp
      stamp=$dir/alpine-recovery.stamp

      work=$(mktemp -d)
      trap 'rm -rf -- "$work"; rm -f -- "$tmp"' EXIT

      mkdir -p -- "$dir"
      # Left behind if an earlier run was interrupted.
      rm -f -- "$tmp"

      # The image's store path identifies its contents.
      if [ -n "$key" ]; then
        wanted="$image $(sha256sum <"$cert" | cut -d ' ' -f 1)"
      else
        wanted="$image unsigned"
      fi
      intact() {
        if [ -n "$key" ]; then
          sbverify --cert "$cert" "$dst" >/dev/null 2>&1
        else
          cmp -s -- "$image" "$dst"
        fi
      }
      if [ -e "$dst" ] && [ -e "$stamp" ] && [ "$(cat -- "$stamp")" = "$wanted" ] && intact; then
        exit 0
      fi

      # The old image stays in place until the new one is complete.
      needed=$(($(stat -c %s -- "$image") + 1048576))
      available=$(df -B1 --output=avail -- "$dir" | tail -n 1)
      if [ "$available" -lt "$needed" ]; then
        echo "alpine-recovery: not enough space on $esp: $needed bytes needed, $available available" >&2
        exit 1
      fi

      echo "Installing the Alpine recovery image..."
      if [ -n "$key" ]; then
        sbsign --key "$key" --cert "$cert" --output "$work/signed.efi" "$image"
        sbverify --cert "$cert" "$work/signed.efi" >/dev/null
        cp -- "$work/signed.efi" "$tmp"
      else
        # Files in the store are read-only, which FAT would record.
        cp --no-preserve=mode -- "$image" "$tmp"
      fi
      sync -- "$tmp"
      mv -f -- "$tmp" "$dst"
      echo "$wanted" >"$stamp"
      sync -f -- "$dst"
    '';
  };

  # Shell commands that install the image. They always succeed: a problem with
  # the recovery image is only reported.
  mkInstallCommand =
    {
      image,
      esp,
      key ? null,
      cert ? null,
    }:
    ''
      if ! ${lib.getExe installer} ${
        lib.escapeShellArgs (
          [
            image
            esp
          ]
          ++ lib.optionals (key != null) [
            key
            cert
          ]
        )
      }; then
        echo >&2
        echo "WARNING: recovery image was not updated. See the error above." >&2
        echo "WARNING: NixOS itself was installed normally." >&2
        echo >&2
      fi
    '';

  # Runs lanzaboote's hook first, and passes on its failure.
  mkHook =
    { lzbtHook, ... }@args:
    writeShellScript "install-boot-loader-and-recovery" ''
      ${lzbtHook} "$@" || exit $?
      ${mkInstallCommand (removeAttrs args [ "lzbtHook" ])}
    '';
}
