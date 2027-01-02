# A disk with just enough of a NixOS installation for nixos-chroot.
{
  pkgs,
  uuid,
}:
let
  inherit (pkgs.pkgsStatic) bash busybox coreutils;

  activate = pkgs.writeText "activate" ''
    #!/nix/store/system/sw/bin/bash
    echo /nix/store/kmod/bin/modprobe > /proc/sys/kernel/modprobe
    test ! -e /fail-activation || exit 1
    : > /activated
  '';
in
pkgs.runCommand "fake-nixos.img" { nativeBuildInputs = [ pkgs.e2fsprogs ]; } ''
  mkdir -p root/{dev,proc,sys,run,etc} root/nix/var/nix/profiles root/nix/store/system/{etc,sw/bin}
  ln -s /nix/store/system root/nix/var/nix/profiles/system-1-link
  ln -s system-1-link root/nix/var/nix/profiles/system
  # The same chain of links as on a real system.
  ln -s /nix/store/system/etc root/etc/static
  ln -s /etc/static/resolv.conf root/etc/resolv.conf
  ln -s /run/systemd/resolve/stub-resolv.conf root/nix/store/system/etc/resolv.conf
  install -m 755 ${activate} root/nix/store/system/activate
  install -m 755 ${bash}/bin/bash ${busybox}/bin/busybox ${coreutils}/bin/coreutils \
    root/nix/store/system/sw/bin/
  ln -s busybox root/nix/store/system/sw/bin/cat
  ln -s coreutils root/nix/store/system/sw/bin/readlink
  mke2fs -q -t ext4 -U ${uuid} -d root $out 64M
''
