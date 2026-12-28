{ pkgs, ... }:
{
  virtualisation.libvirtd.enable = true;
  programs.dconf.enable = true;

  # The upstream template enables --network-veth by default. Do not create a
  # veth for nspawn machines unless a per-machine .nspawn file requests one.
  systemd.services."systemd-nspawn@".serviceConfig.ExecStart = [
    ""
    "${pkgs.systemd}/bin/systemd-nspawn --quiet --keep-unit --boot --link-journal=try-guest -U --settings=override --machine=%i"
  ];
  systemd.services.nspawn-mount-debian = {
    description = "Mount nspawn debian home on host";

    requires = [ "systemd-nspawn@debian.service" ];
    bindsTo = [ "systemd-nspawn@debian.service" ];
    after = [ "systemd-nspawn@debian.service" ];

    wantedBy = [ "multi-user.target" ];

    path = [
      pkgs.util-linux
      pkgs.systemd
      pkgs.coreutils
    ];

    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      TimeoutStartSec = 30;
    };

    script = ''
      set -eu

      mkdir -p /mnt/debian

      PID=$(machinectl show debian -p Leader --value)

      if [ -z "$PID" ] || [ "$PID" = "0" ]; then
        echo "Container is not running"
        exit 1
      fi

      mount --rbind "/var/lib/machines/debian/home/zzzsy" /mnt/debian
      mount --make-rslave /mnt/debian
    '';

    preStop = ''
      if mountpoint -q /mnt/debian; then
        umount -R /mnt/debian
      fi
    '';
  };

  environment.systemPackages = with pkgs; [
    virt-manager
    virtiofsd
    #qemu
    #qemu_kvm
    #guestfs-tools
  ];
}
