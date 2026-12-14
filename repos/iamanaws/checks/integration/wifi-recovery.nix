# nix build .#tests.nixos.services.wifi-recovery
{
  lib,
  pkgs,
  nixosModules,
  ...
}:
let
  keys = import (pkgs.path + /nixos/tests/ssh-keys.nix) pkgs;
  credentials = pkgs.writeText "test-wifi.env" ''
    WIFI_1_SSID=normal-wifi
    WIFI_1_PSK=test-normal-password
    WIFI_2_SSID=absent-2
    WIFI_2_PSK=test-normal-password
    RECOVERY_PSK=test-recovery-password
  '';
  radio = index: {
    networking = {
      useDHCP = false;
      interfaces.eth1.ipv4.addresses = lib.mkForce [
        {
          address = "192.168.1.${toString index}";
          prefixLength = 24;
        }
      ];
    };
    services.vwifi = {
      module = {
        enable = true;
        macPrefix = "74:F8:F6:00:0${toString index}";
      };
      client = {
        enable = true;
        serverAddress = "192.168.1.1";
        serverPort = 8212;
      };
    };
    systemd.services.vwifi-client = {
      after = lib.mkForce [
        "network-addresses-eth1.service"
        "vwifi-add-interfaces.service"
      ];
      requires = lib.mkForce [ "network-addresses-eth1.service" ];
    };
    virtualisation.memorySize = 512;
  };
  managed = {
    networking.networkmanager = {
      enable = true;
      unmanaged = [
        "eth0"
        "eth1"
      ];
      logLevel = "INFO";
    };
    networking.wireless.enable = lib.mkOverride 0 true;
    systemd.services.NetworkManager.after = [ "vwifi-client.service" ];
  };
in
{
  name = "wifi-recovery";
  globalTimeout = 900;
  nodes = {
    router = {
      imports = [ (radio 1) ];
      services = {
        vwifi.server = {
          enable = true;
          ports.tcp = 8212;
          openFirewall = true;
        };
        hostapd = {
          enable = true;
          radios.wlan0 = {
            band = "2g";
            channel = 6;
            countryCode = "US";
            networks.wlan0 = {
              ssid = "normal-wifi";
              # Frequent beacons tolerate the virtual radio transport's latency.
              settings.beacon_int = 20;
              authentication = {
                mode = "wpa3-sae-transition";
                wpaPassword = "test-normal-password";
                saePasswords = [ { password = "test-normal-password"; } ];
              };
            };
          };
        };
        dnsmasq = {
          enable = true;
          settings = {
            interface = "wlan0";
            bind-dynamic = true;
            dhcp-range = "192.168.50.50,192.168.50.100,255.255.255.0,1h";
            dhcp-option = [
              "3"
              "6"
            ];
          };
        };
      };
      systemd.services.hostapd.after = [ "vwifi-client.service" ];
      networking.interfaces.wlan0.ipv4.addresses = [
        {
          address = "192.168.50.1";
          prefixLength = 24;
        }
      ];
      networking.firewall.interfaces.wlan0.allowedUDPPorts = [ 67 ];
    };
    machine = {
      imports = [
        (radio 2)
        managed
        nixosModules.services.wifi-recovery
        nixosModules.services.openssh
      ];
      networking.networkmanager.ensureProfiles.environmentFiles = [ credentials ];
      # Frequent beacons tolerate the virtual radio transport's latency
      # wpa_supplicant only applies its config to the interfaces listed here
      networking.wireless = {
        interfaces = [ "wlan0" ];
        extraConfig = "beacon_int=20";
      };
      users.users.iamanaws = {
        isNormalUser = true;
        extraGroups = [ "wheel" ];
        openssh.authorizedKeys.keys = [ keys.snakeOilEd25519PublicKey ];
      };
      security.sudo.wheelNeedsPassword = false;
    };
    client = {
      imports = [
        (radio 3)
        managed
      ];
      networking.networkmanager.ensureProfiles.profiles.repair = {
        connection = {
          id = "repair";
          type = "wifi";
          interface-name = "wlan0";
          autoconnect = false;
          auth-retries = 1;
        };
        wifi.ssid = "machine-recovery";
        wifi-security = {
          key-mgmt = "wpa-psk";
          psk = "test-recovery-password";
        };
        ipv4.method = "auto";
        ipv6.method = "disabled";
      };
      environment.etc."test-key" = {
        source = keys.snakeOilEd25519PrivateKey;
        mode = "0600";
      };
    };
  };
  testScript = ''
    from datetime import timedelta

    timeout = timedelta(seconds=90)
    ssh = ("ssh -p 3939 -i /etc/test-key -o StrictHostKeyChecking=no "
           "-o UserKnownHostsFile=/dev/null -o BatchMode=yes -o ConnectTimeout=5 iamanaws@10.42.0.1")

    def active(name):
        machine.wait_until_succeeds(
            "nmcli -g GENERAL.STATE device show wlan0 | grep -q '^100 ' && "
            f"nmcli -g GENERAL.CONNECTION device show wlan0 | grep -Fx '{name}'",
            timeout=timeout,
        )

    def repair_access():
        active("machine-recovery")
        machine.wait_for_unit("sshd.service", timeout=timeout)
        machine.wait_for_open_port(3939, timeout=timeout)
        client.wait_until_succeeds("nmcli --wait 20 connection up repair", timeout=timeout)
        client.succeed(f"{ssh} 'test $(id -un) = iamanaws'")

    def router_ready():
        router.wait_until_succeeds("hostapd_cli -i wlan0 status | grep -Fx 'state=ENABLED'", timeout=timeout)

    # Both stations need the virtual radio server. The machine also needs a visible AP at boot.
    router.start()
    router.wait_for_open_port(8212, timeout=timeout)
    client.start()
    router.wait_for_unit("hostapd.service", timeout=timeout)
    router.wait_for_unit("dnsmasq.service", timeout=timeout)
    router_ready()
    machine.start(allow_reboot=True)
    machine.wait_for_unit("NetworkManager.service", timeout=timeout)

    with subtest("Prefer saved Wi-Fi, then try its compatibility profile before recovery"):
        active("wifi-1")
        machine.succeed("ping -c 1 -I wlan0 192.168.50.1")
        router.succeed("hostapd_cli -i wlan0 all_sta | grep -Fx 'auth_alg=3'")
        machine.succeed("test $(stat -c %a /run/NetworkManager/system-connections/machine-recovery.nmconnection) = 600")
        machine.succeed("nmcli connection modify wifi-1 wifi-sec.psk incorrect-password")
        machine.fail("nmcli --wait 60 connection up wifi-1", timeout=timeout)
        active("wifi-3")
        router.succeed("hostapd_cli -i wlan0 all_sta | grep -Fx 'auth_alg=0'")
        # Restore the primary connection before testing loss of the access point.
        machine.succeed("nmcli connection modify wifi-1 wifi-sec.psk test-normal-password")
        machine.succeed("nmcli --wait 60 connection up wifi-1", timeout=timeout)
        active("wifi-1")

    with subtest("Losing Wi-Fi opens a password-protected recovery hotspot"):
        router.succeed("systemctl stop hostapd.service")
        active("machine-recovery")
        client.wait_for_unit("NetworkManager.service", timeout=timeout)
        client.wait_until_succeeds("nmcli -g SSID device wifi list --rescan yes | grep -Fx machine-recovery", timeout=timeout)
        client.succeed("nmcli connection modify repair wifi-sec.psk incorrect-password")
        client.fail("nmcli --wait 60 connection up repair", timeout=timeout)
        client.succeed("journalctl -b -u wpa_supplicant --grep='WRONG_KEY|CTRL-EVENT-AUTH-REJECT.*auth_type=3' --quiet")
        client.succeed("nmcli connection modify repair wifi-sec.psk test-recovery-password")
        repair_access()

    with subtest("Recovery does not route clients into another network"):
        client.succeed("ip route add 198.51.100.1/32 via 10.42.0.1 dev wlan0")
        router.succeed("ip addr add 198.51.100.1/32 dev lo")
        router.succeed("ip route add 10.42.0.0/24 via 192.168.1.2")
        machine.succeed("ip route add 198.51.100.1/32 via 192.168.1.1")
        machine.succeed("ping -c 1 198.51.100.1")
        client.fail("ping -c 1 -W 2 198.51.100.1")

    with subtest("Keep SSH recovery when Wi-Fi returns until an explicit retry"):
        router.succeed("systemctl start hostapd.service")
        router_ready()
        client.succeed(f"{ssh} 'sudo systemctl restart NetworkManager-ensure-profiles'", timeout=timeout)
        active("machine-recovery")
        # The SSH transport may close as the machine switches back to station mode.
        client.execute(f"{ssh} 'sudo nmcli --wait 0 connection up wifi-1'", timeout=timeout)
        active("wifi-1")

    with subtest("A failed retry stays repairable with bad credentials or missing DHCP"):
        for profile in ("wifi-1", "wifi-3"):
            machine.succeed(f"nmcli connection modify {profile} wifi-sec.psk incorrect-password")
        machine.fail("nmcli --wait 60 connection up wifi-1", timeout=timeout)
        repair_access()

        router.succeed("systemctl stop dnsmasq.service")
        for profile in ("wifi-1", "wifi-3"):
            # Shorten only the simulated DHCP outage, leaving production profiles unchanged.
            machine.succeed(f"nmcli connection modify {profile} wifi-sec.psk test-normal-password ipv4.dhcp-timeout 5")
        machine.fail("nmcli --wait 60 connection up wifi-1", timeout=timeout)
        repair_access()
        router.succeed("systemctl start dnsmasq.service")
        machine.succeed("nmcli --wait 60 connection up wifi-1", timeout=timeout)
        active("wifi-1")

    with subtest("Booting without a saved network also permits repair"):
        router.succeed("systemctl stop hostapd.service")
        machine.reboot()
        repair_access()
  '';
}
