# Makes boot.loader.systemd-boot.memtest86 work with lanzaboote, which ignores it.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  # Its module may not be imported at all.
  lanzaboote = config.boot.lanzaboote or { enable = false; };
  inherit (config.boot.loader.systemd-boot) memtest86;
  esp = config.boot.loader.efi.efiSysMountPoint;

  entry = pkgs.writeText "memtest86plus.conf" ''
    title Memtest86+
    version ${pkgs.memtest86plus.version}
    efi /EFI/memtest86plus/memtest86plus.efi
    sort-key ${memtest86.sortKey}
  '';
in
{
  # At run time, because the private key must stay out of the Nix store.
  systemd.services.install-memtest86 = lib.mkIf (lanzaboote.enable && memtest86.enable) {
    description = "Install Memtest86+ on the EFI system partition";
    wantedBy = [ "multi-user.target" ];
    # With boot.lanzaboote.autoGenerateKeys, this makes the keys.
    after = [ "generate-sb-keys.service" ];
    unitConfig.RequiresMountsFor = [
      esp
      (toString lanzaboote.privateKeyFile)
    ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      PrivateTmp = true;
    };
    path = [
      pkgs.diffutils
      pkgs.sbsigntool
    ];
    environment = {
      IMAGE = "${pkgs.memtest86plus.efi}";
      ENTRY = "${entry}";
      # Not interpolated, so that Nix does not copy the key to the store.
      KEY = toString lanzaboote.privateKeyFile;
      CERT = toString lanzaboote.publicKeyFile;
      ESP = esp;
    };
    script = ''
      dst=$ESP/EFI/memtest86plus/memtest86plus.efi
      stamp=$ESP/EFI/memtest86plus/stamp
      conf=$ESP/loader/entries/memtest86plus.conf
      mkdir -p "''${dst%/*}" "''${conf%/*}"

      # Do not write to the ESP on every boot. The store path stands for the
      # contents, since signing changes them.
      if ! { [ -e "$stamp" ] && [ "$(cat "$stamp")" = "$IMAGE" ] \
        && sbverify --cert "$CERT" "$dst" >/dev/null 2>&1; }; then
        sbsign --key "$KEY" --cert "$CERT" --output /tmp/signed.efi "$IMAGE"
        cp /tmp/signed.efi "$dst.tmp"
        sync "$dst.tmp"
        mv -f "$dst.tmp" "$dst"
        echo "$IMAGE" > "$stamp"
      fi
      if ! cmp -s "$ENTRY" "$conf"; then
        cp --no-preserve=mode "$ENTRY" "$conf"
      fi
      sync -f "$dst"
    '';
  };
}
