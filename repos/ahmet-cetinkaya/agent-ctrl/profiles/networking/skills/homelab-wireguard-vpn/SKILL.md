---
name: homelab-wireguard-vpn
description: WireGuard VPN server setup, peer configuration, key generation, split tunneling vs full tunnel routing, and remote access to a home network from mobile and laptop clients. Use when setting up remote access to a home network, adding a client, or when a tunnel does not connect or pass traffic.
metadata:
  origin: community
---

# Homelab WireGuard VPN

Before you start: does the ISP give a public address? Behind CGNAT a port forward cannot work, so use IPv6, a small VPS as a relay, or an overlay such as Tailscale. The home network must not be `192.168.0.0/24` or `192.168.1.0/24`, or it collides with the network the client is on.

## Server

```bash
umask 077
wg genkey | tee server.key | wg pubkey > server.pub
```

```ini
# /etc/wireguard/wg0.conf, mode 600
[Interface]
Address = 10.8.0.1/24
ListenPort = 51820
PrivateKey = <server private key>
# Replace eth0 with the interface from `ip route show default`
PostUp = iptables -A FORWARD -i wg0 -o eth0 -j ACCEPT; iptables -A FORWARD -i eth0 -o wg0 -m conntrack --ctstate RELATED,ESTABLISHED -j ACCEPT; iptables -t nat -A POSTROUTING -s 10.8.0.0/24 -o eth0 -j MASQUERADE
PostDown = iptables -D FORWARD -i wg0 -o eth0 -j ACCEPT; iptables -D FORWARD -i eth0 -o wg0 -m conntrack --ctstate RELATED,ESTABLISHED -j ACCEPT; iptables -t nat -D POSTROUTING -s 10.8.0.0/24 -o eth0 -j MASQUERADE

[Peer]
# phone
PublicKey = <phone public key>
AllowedIPs = 10.8.0.2/32
```

Set `net.ipv4.ip_forward=1` in `/etc/sysctl.d/`, run `systemctl enable --now wg-quick@wg0`, and forward UDP 51820 to this host only.

## Client

```ini
[Interface]
PrivateKey = <phone private key>
Address = 10.8.0.2/32
DNS = 192.168.30.2            # optional: the home resolver; add its subnet to AllowedIPs

[Peer]
PublicKey = <server public key>
Endpoint = vpn.example.com:51820
AllowedIPs = 192.168.10.0/24, 192.168.30.0/24
PersistentKeepalive = 25
```

- `AllowedIPs` means two things: on the client it is the list of routes sent into the tunnel, on the server it is the addresses that the peer may use. Two peers on one server must not overlap.
- Split tunnel: list only the home subnets. Full tunnel: `0.0.0.0/0, ::/0`; without `::/0`, IPv6 leaves outside the tunnel. Home upload speed is then the limit everywhere.
- To limit what a client can reach, use the server's firewall. The client can edit its own `AllowedIPs`.
- One key pair per device, so that a lost phone can be revoked by removing one peer. Generate the key on the device or show the configuration as a QR code (`qrencode -t ansiutf8`). Never print, log, or commit a private key.

With a dynamic address, run a DDNS client on the gateway, and keep its token in a file with mode 600.

## It does not work

`sudo wg show` separates the two cases:

| Latest handshake | Cause |
| --- | --- |
| Never | Endpoint name, port forward, CGNAT, a blocked UDP port, or a wrong public key. WireGuard logs nothing by default. |
| Recent, but no traffic | IP forwarding, firewall or NAT on the server, a missing subnet in the client's `AllowedIPs`, or the same subnet on both sides |
| Works, then large transfers stall | MTU: try `MTU = 1380` or lower on the client |
