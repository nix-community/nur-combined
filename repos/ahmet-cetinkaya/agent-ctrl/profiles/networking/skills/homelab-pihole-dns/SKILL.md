---
name: homelab-pihole-dns
description: Pi-hole installation, blocklist management, DNS-over-HTTPS setup, DHCP integration, local DNS records, and troubleshooting broken DNS resolution on a home network. Use when installing or upgrading Pi-hole, adding local names or encrypted upstream DNS, or when devices lose DNS.
metadata:
  origin: community
---

# Homelab Pi-hole DNS

Written for Pi-hole v6. The `WEBPASSWORD`, `PIHOLE_DNS_`, and `DNSMASQ_LISTENING` variables and `/etc/dnsmasq.d` files from v5 guides have no effect here.

DNS is a dependency of every device. Before you change it, know how a client gets DNS back when Pi-hole is down.

## Install

Give the host a fixed address first (a DHCP reservation, or `nmcli` on Raspberry Pi OS Bookworm and later; `dhcpcd.conf` is not read there).

```yaml
services:
  pihole:
    image: pihole/pihole:<pinned tag>
    ports: ["53:53/tcp", "53:53/udp", "80:80/tcp"]
    environment:
      TZ: "Europe/Istanbul"
      FTLCONF_webserver_api_password: "${PIHOLE_PASSWORD}"
      FTLCONF_dns_upstreams: "1.1.1.1;1.0.0.1"
      FTLCONF_dns_listeningMode: "ALL"   # needed on Docker's bridge network
    volumes: ["./etc-pihole:/etc/pihole"]
    restart: unless-stopped
```

- Without a password variable, Pi-hole creates a random one and prints it in the log.
- `NET_ADMIN` and port 67 are needed only when Pi-hole serves DHCP.
- If port 53 is taken, `systemd-resolved` usually holds it. Set `DNSStubListener=no`.
- `listeningMode: ALL` answers any client that reaches the port. Do not forward port 53 from the internet.

## Point the network at it

1. Test one client: `dig @<pihole-ip> example.com`.
2. Set the address as DNS in the router's DHCP options, then renew a lease.
3. Do not add a public resolver as the secondary. Clients use both, so blocking becomes random. For redundancy run a second Pi-hole.
4. Enable DHCP on Pi-hole only after you turn it off on the router.

## Encrypted upstream

`cloudflared proxy-dns` was removed in 2026. Use `dnscrypt-proxy` (or a local `unbound` for recursion):

1. `sudo systemctl edit dnscrypt-proxy.socket`, and under `[Socket]` clear `ListenStream=` and `ListenDatagram=`, then set both to `127.0.0.1:5053`.
2. In `dnscrypt-proxy.toml` set `listen_addresses = []` and choose `server_names`.
3. `sudo pihole-FTL --config dns.upstreams '["127.0.0.1#5053"]'`

In Docker, `127.0.0.1` is the container itself: run the proxy as a second service and use its address.

## Local names

Create records under `home.arpa` in Settings > Local DNS Records, for example `nas.home.arpa`. Use a CNAME for several services on one host. Do not use `.local`.

## Commands

```bash
pihole status
pihole -q example.com        # which list blocks it
pihole allow example.com
pihole -t                    # live queries
pihole -g                    # update the lists
pihole reloaddns
```

A device that ignores Pi-hole uses its own resolver or DNS over HTTPS. Block outbound port 53 except from Pi-hole, and block known DoH hosts, only if the user wants that.
