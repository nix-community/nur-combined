{ lib, self, ... }:

let
  wgPort = 51820;

  extraPeer = {
    ip = "10.23.0.99";
    wgPublicKey = "HzHjBd77LxirSalV00VkObGz8Ma+BShX1DzZdZE7sCM=";
    peeringPublicKey = "5sUJnS3OZ1aKKwltFj5SQH8bIgwy+psf5aLkvaoVDE8=";
  };

  nodesInfo = {
    node1 = {
      ip = "10.23.0.1";
      wgPrivateKey = "mG9AxE5FfYpAr+6pEkX4Qr0GbR0qRcqLRP5Y6D4rMGU=";
      wgPublicKey = "nsUpPhKQfuUur+Rhi9f6n5dO1x9ahr2ASoWanAj5w1s=";
      peeringPrivateKey = "DIdcThlDlg0W8Ov5C9fGmt78b8HrPm0oANL0VBalmrU=";
      peeringPublicKey = "MoreU9K7qOU5fOKbtW1V+m2Ay5HN7HMC1Nx0MeucEwE=";
    };
    node2 = {
      ip = "10.23.0.2";
      wgPrivateKey = "0OYRlfx6QkvPrJICkDZ8Oa6MfACzSZhKiw34kaU4fWo=";
      wgPublicKey = "PEQC19WeY+ctNoVItU+jFAFNAYP5TZcOysO2fJT1mGM=";
      peeringPrivateKey = "+EZ7E44zMQAvAaBYm5+CCgI/HpsTahyMlLFyHXCn0R4=";
      peeringPublicKey = "op77OLENJyoe7/ZO8KxtuE5FQhg+vjEHzrBA4yj7zO0=";
    };
  };

  mkNode =
    own: other:
    { pkgs, ... }:
    {
      imports = [ self.nixosModules.wgap ];

      environment.systemPackages = [
        pkgs.iproute2
        pkgs.wireguard-tools
      ];

      networking.wireguard.interfaces.wg0 = {
        ips = [ "${own.ip}/24" ];
        privateKey = own.wgPrivateKey;
        listenPort = wgPort;
        peers = [
          {
            publicKey = other.wgPublicKey;
            allowedIPs = [ "${other.ip}/32" ];
          }
          {
            publicKey = extraPeer.wgPublicKey;
            allowedIPs = [ "${extraPeer.ip}/32" ];
          }
        ];
      };

      services.wgap = {
        enable = true;
        secretsFile = pkgs.writeText "wgap-secrets.toml" ''
          [local]
          peering_privkey = "${own.peeringPrivateKey}"
        '';
        extraPeeringPubkeys = {
          ${other.wgPublicKey} = other.peeringPublicKey;
          ${extraPeer.wgPublicKey} = extraPeer.peeringPublicKey;
        };
        settings = {
          local = {
            interface = "wg0";
            discovery_interval = 1;
            allowed_interfaces = [ "eth1" ];
          };
          peers = [
            {
              wg_pubkey = extraPeer.wgPublicKey;
            }
          ];
        };
      };
    };
in
{
  name = "wgap";

  nodes = {
    node1 = mkNode nodesInfo.node1 nodesInfo.node2;
    node2 = mkNode nodesInfo.node2 nodesInfo.node1;
  };

  testScript = ''
    import datetime as dt

    start_all()

    with subtest("start wgap"):
        node1.wait_for_unit("wgap.service")
        node2.wait_for_unit("wgap.service")

    with subtest("configure WireGuard peers"):
        node1.wait_until_succeeds(
            "wg show wg0 peers | grep -F '${nodesInfo.node2.wgPublicKey}'",
            timeout=dt.timedelta(seconds=60),
        )
        node2.wait_until_succeeds(
            "wg show wg0 peers | grep -F '${nodesInfo.node1.wgPublicKey}'",
            timeout=dt.timedelta(seconds=60),
        )

    with subtest("discover peers over the LAN"):
        node1_ip = node1.succeed("ip -4 -o addr show dev eth1 | awk '{print $4}' | cut -d/ -f1").strip()
        node2_ip = node2.succeed("ip -4 -o addr show dev eth1 | awk '{print $4}' | cut -d/ -f1").strip()
        assert node1_ip and node2_ip and node1_ip != node2_ip
        node1.wait_until_succeeds(
            f"wg show wg0 endpoints | grep -F '${nodesInfo.node2.wgPublicKey}' | grep -F '{node2_ip}:${toString wgPort}'",
            timeout=dt.timedelta(seconds=60),
        )
        node2.wait_until_succeeds(
            f"wg show wg0 endpoints | grep -F '${nodesInfo.node1.wgPublicKey}' | grep -F '{node1_ip}:${toString wgPort}'",
            timeout=dt.timedelta(seconds=60),
        )
  '';

  meta.maintainers = with lib.maintainers; [
    bartoostveen
  ];
}
