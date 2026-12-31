{ lib, pkgs, ... }:

let
  # Independent display names for the app. This guest has no Wi-Fi hardware.
  ssidRadio0 = "BerryEngine";
  ssidRadio1 = "BerryEngine";
  mac = "00:48:54:20:b7:ff";
  address = "192.168.88.100"; # DHCP reservation for br-lan
  upstream = "192.168.88.254";

  openwrtVersion = "24.10.8";
  openwrtOSRelease = pkgs.writeText "leigod-os-release" ''
    ID=openwrt
    NAME="OpenWrt"
    VERSION_ID="${openwrtVersion}"
    PRETTY_NAME="OpenWrt compatible NixOS microVM"
  '';
  # Keep ordinary shell tools in one static binary; network control stays native.
  busyboxStatic = pkgs.pkgsStatic.busybox;
  guest = pkgs.callPackage ./guest/package.nix {
    inherit address upstream;
    busybox = busyboxStatic;
  };
  inherit (guest) ubus acceleratedTools;
  # Keep repeated lookups off the 9p store. Give each build its own tmpfs copy.
  acceleratedToolsDir = "/run/${baseNameOf acceleratedTools}";
  network = "${guest.network}/bin/leigod-network";
in

{
  networking.hostName = "leigod";
  # The host store is immutable and read-only; cache metadata instead of a 9p RPC per import.
  fileSystems."/nix/.ro-store".options = [ "cache=loose" ];
  system.build.leigodGuest = guest;
  system.stateVersion = "26.05";
  microvm = {
    hypervisor = "qemu";
    vcpu = 2;
    mem = 512;
    socket = "control.sock";
    qemu = {
      serialConsole = false;
      extraArgs = [
        "-serial"
        "unix:console.sock,server=on,wait=off"
        # The existing macvtap backend is a TAP netdev with two inherited fds.
        "-set"
        "netdev.vm0.vhost=on"
      ];
    };
    interfaces = [
      {
        type = "macvtap";
        id = "vm0";
        inherit mac;
        macvtap.link = "bond0";
        macvtap.mode = "vepa";
      }
    ];
    shares = [
      {
        source = "/nix/store";
        mountPoint = "/nix/.ro-store";
        tag = "store";
        proto = "9p";
        readOnly = true;
      }
      {
        source = "seed";
        mountPoint = "/mnt/seed";
        tag = "seed";
        proto = "9p";
        readOnly = true;
      }
    ];
    volumes = [
      {
        image = "state.img";
        size = 256;
        mountPoint = "/var/lib/leigod";
      }
    ];
  };

  networking.useDHCP = false;
  networking.useNetworkd = true;
  networking.usePredictableInterfaceNames = false;
  systemd.network = {
    netdevs."10-lan".netdevConfig = {
      Name = "br-lan";
      Kind = "bridge";
      MACAddress = mac;
    };
    networks = {
      "10-ethernet" = {
        matchConfig.Name = "eth0";
        networkConfig.Bridge = "br-lan";
      };
      "20-lan" = {
        matchConfig.Name = "br-lan";
        networkConfig = {
          DHCP = "ipv4";
          IPv6AcceptRA = false;
          LinkLocalAddressing = "no";
        };
        dhcpV4Config.ClientIdentifier = "mac";
        linkConfig.RequiredForOnline = "routable";
      };
    };
  };
  systemd.network.wait-online.enable = true;
  boot.kernelModules = [
    "nf_tables"
    "nft_tproxy"
    "nft_socket"
  ];
  boot.kernelParams = [ "console=ttyAMA0" ];
  boot.kernel.sysctl = {
    "net.ipv4.ip_forward" = 1;
    "net.ipv4.conf.all.send_redirects" = 0;
    "net.ipv4.conf.default.send_redirects" = 0;
    "net.ipv4.conf.all.rp_filter" = 0;
    "net.ipv4.conf.default.rp_filter" = 0;
  };
  # Dedicated LAN appliance: the accelerator owns its dynamic TPROXY table.
  networking.firewall.enable = false;
  services.resolved.enable = false;
  networking.nameservers = [ upstream ];
  time.timeZone = "Asia/Taipei";
  environment.systemPackages = with pkgs; [
    ubus
    uci
    nftables
    iproute2
    conntrack-tools
    iputils
    tcpdump
    strace
    procps
    busybox
    curl
    jq
  ];
  environment.etc.openwrt_release.text = ''
    DISTRIB_ID='OpenWrt'
    DISTRIB_RELEASE='${openwrtVersion}'
    DISTRIB_TARGET='armsr/armv8'
    DISTRIB_ARCH='aarch64_generic'
    DISTRIB_DESCRIPTION='OpenWrt compatible NixOS microVM'
  '';
  systemd.tmpfiles.rules = [
    "C ${acceleratedToolsDir} 0555 root root - ${acceleratedTools}"
    "d /var/lib/leigod/bin 0700 root root -"
    "d /var/lib/leigod/config 0700 root root -"
    "d /var/lib/leigod/runtime 0700 root root -"
    "L+ /tmp/acc - - - - /var/lib/leigod/runtime"
    "f /tmp/dhcp.leases 0644 root root -"
    "d /usr/sbin 0755 root root -"
    "d /usr/sbin/leigod 0700 root root -"
    "L+ /etc/config - - - - /var/lib/leigod/config"
  ];
  # The updater compares /proc/self/exe with this literal path. A symlink
  # resolves to /var/lib/... and incorrectly looks like a staged installer.
  systemd.mounts = [
    {
      what = "/var/lib/leigod/bin";
      where = "/usr/sbin/leigod";
      type = "none";
      options = "bind";
      # This late bind needs directories from tmpfiles, which runs AFTER
      # local-fs.target. A mount's default Before=local-fs.target would cycle.
      unitConfig.DefaultDependencies = false;
      conflicts = [ "umount.target" ];
      wantedBy = [ "multi-user.target" ];
      requires = [
        "var-lib-leigod.mount"
        "systemd-tmpfiles-setup.service"
      ];
      after = [
        "var-lib-leigod.mount"
        "systemd-tmpfiles-setup.service"
      ];
      before = [ "umount.target" ];
    }
  ];
  services.getty.autologinUser = "root";
  # DNS stays available even when the accelerator service is stopped.
  systemd.services.leigod-dns-fallback = {
    description = "Leigod idle DNS forwarding";
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${network} dns-on";
    };
  };
  systemd.services.leigod = {
    description = "Leigod LAN accelerator";
    wantedBy = [ "multi-user.target" ];
    wants = [ "network-online.target" ];
    after = [
      "network-online.target"
      "usr-sbin-leigod.mount"
      "leigod-dns-fallback.service"
    ];
    requires = [
      "mnt-seed.mount"
      "usr-sbin-leigod.mount"
    ];
    path = with pkgs; [
      acceleratedToolsDir
      ubus
      nftables
      iptables
      iproute2
      conntrack-tools
      iputils
      bash
      busyboxStatic
    ];
    environment = {
      LC_ALL = "C";
      SSL_CERT_FILE = "/etc/ssl/certs/ca-certificates.crt";
      SSL_CERT_DIR = "/etc/ssl/certs";
    };
    preStart = ''
      if [ ! -e /var/lib/leigod/initialized ]; then
        cp -r /mnt/seed/config/. /var/lib/leigod/config/
        install -m 0755 /mnt/seed/acc-gw.router.arm64 /var/lib/leigod/bin/acc-gw.router.arm64
        touch /var/lib/leigod/initialized
      fi
      touch /etc/config/wireless
      uci set wireless.default_radio0=wifi-iface
      uci set wireless.default_radio0.ssid=${lib.escapeShellArg ssidRadio0}
      uci set wireless.default_radio1=wifi-iface
      uci set wireless.default_radio1.ssid=${lib.escapeShellArg ssidRadio1}
      uci commit wireless
      # Board::get_wan_traffic reads UCI network.wan before /proc/net/dev.
      # Both logical interfaces use the same physical LAN bridge in this appliance.
      touch /etc/config/network
      uci set network.wan=interface
      uci set network.wan.device=br-lan
      uci set network.wan.proto=dhcp
      uci commit network
    '';
    serviceConfig = {
      WorkingDirectory = "/usr/sbin/leigod";
      ExecStart = "${guest}/bin/leigod-supervise";
      ExecStopPost = [
        "${network} cleanup"
        "${network} dns-on"
      ];
      Restart = "on-failure";
      RestartSec = 5;
      UMask = "0077";
      ReadOnlyPaths = [ acceleratedToolsDir ];
      # Keep the OpenWrt identity and lightweight /bin/sh private to this service.
      BindReadOnlyPaths = [
        "${openwrtOSRelease}:/etc/os-release"
        "${acceleratedToolsDir}/bin:/bin"
      ];
    };
  };
}
