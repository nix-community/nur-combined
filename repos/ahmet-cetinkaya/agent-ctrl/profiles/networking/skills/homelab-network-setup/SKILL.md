---
name: homelab-network-setup
description: Practical home and homelab network planning for gateways, switches, access points, IP ranges, DHCP reservations, DNS, cabling, and common beginner mistakes. Use when planning or restructuring a home network, or choosing its gateway, address ranges, or local names.
metadata:
  origin: community
---

# Homelab Network Setup

Plan first: draw what exists, then change one thing at a time. For the order of a change and the way back, use `homelab-network-readiness`.

## Roles

One device routes, filters, and hands out DHCP. Everything else only switches or bridges. A second router used as an access point must have its DHCP server off and run in bridge mode, or you get double NAT and conflicting leases.

| Gateway | Fits |
| --- | --- |
| ISP router | Internet only; usually no VLANs |
| UniFi | Managed from one UI; ties you to one vendor |
| OPNsense, pfSense | VLANs, firewall, VPN, and DNS with full control |
| MikroTik | Powerful and cheap; easy to misconfigure |

If more networks may come later, buy a switch and access points that support VLANs now.

## Addresses and names

- Do not use `192.168.0.0/24` or `192.168.1.0/24`. They collide with hotel, office, and ISP networks as soon as you use a VPN.
- Use one `/24` per future zone, with the VLAN ID in the third octet: `192.168.10.0/24` trusted, `20` IoT, `30` servers, `40` guest, `99` management.
- In each: `.1` gateway, `.2`-`.49` reserved for infrastructure, `.50`-`.240` DHCP.
- Give every host that you connect to by name or bookmark a DHCP reservation.
- Name hosts under `home.arpa` (RFC 8375). `.local` belongs to mDNS, and `home.lan` can leak to public DNS.

## Physical

Wire the access points; a wireless backhaul can halve the throughput. Label both ends of each cable and keep a port map. Put the gateway, switch, and DNS server on a UPS.

## Internet slow or unstable

Check in this order: double NAT, a second DHCP server, a wireless backhaul, then `network-interface-health` on the uplinks.
