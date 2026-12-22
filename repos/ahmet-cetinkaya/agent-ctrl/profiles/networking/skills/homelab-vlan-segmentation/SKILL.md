---
name: homelab-vlan-segmentation
description: Segmenting home networks into VLANs for IoT, guest, trusted, and server traffic using UniFi, pfSense/OPNsense, and MikroTik — including switch trunk config, firewall rules, and wireless SSID mapping. Use when creating VLANs, isolating IoT or guest devices, or debugging traffic between VLANs.
metadata:
  origin: community
---

# Homelab VLAN Segmentation

A VLAN separates broadcast domains. **It does not isolate anything until firewall rules exist**, because the gateway routes between VLANs by default. Use the address plan in `homelab-network-setup`, and the zones and change order in `homelab-network-readiness`.

## Policy

| From | To | Rule |
| --- | --- | --- |
| IoT, guest | DNS resolver, port 53 | allow; place it above the blocks |
| IoT | all private ranges | block, with named exceptions such as Home Assistant |
| Guest | all private ranges, other guests | block |
| IoT, guest | internet | allow |
| Trusted | servers | allow the services in use |
| Admin devices only | management | allow |
| Servers | trusted | block new connections |

Allow established and related traffic first. Then trusted devices can start a connection to IoT devices, and IoT devices can only answer.

## Ports

- Router, switch, and access point links are trunks: tagged with exactly the VLANs they need.
- An end device gets an access port: one untagged VLAN.
- Use an unused VLAN as the native VLAN, and keep management tagged.
- Casting and printing across VLANs need an mDNS reflector on the gateway, not a wider firewall rule.

## Platform notes

**UniFi.** Create one network per VLAN, assign each SSID to its network, and mark the guest network as isolated. Menu names change between versions, so check the installed one.

**pfSense, OPNsense.** Rules apply on the interface where traffic enters, top down, first match wins. A new interface blocks everything until you add a rule. On the IoT interface: allow DNS to the resolver, block an alias with the private ranges, allow any.

**MikroTik.** Order matters, because the last step can lock you out:

1. Create the bridge with `vlan-filtering=no`.
2. Add the ports: trunks with `frame-types=admit-only-vlan-tagged`, access ports with their `pvid`.
3. Add the `/interface bridge vlan` entries. Before RouterOS 7.16 also list `bridge` itself as tagged, or the gateway addresses do not work.
4. Create the VLAN interfaces, addresses, DHCP servers, and firewall rules. Include the VLAN that you manage the router from.
5. Turn on Safe Mode, then set `vlan-filtering=yes`.

```text
/ip firewall address-list
add list=private address=10.0.0.0/8
add list=private address=172.16.0.0/12
add list=private address=192.168.0.0/16
/ip firewall filter
add chain=forward connection-state=established,related action=accept
add chain=forward src-address=192.168.20.0/24 dst-address=192.168.30.2 protocol=udp dst-port=53 action=accept
add chain=forward src-address=192.168.20.0/24 dst-address=192.168.30.2 protocol=tcp dst-port=53 action=accept
add chain=forward src-address=192.168.20.0/24 dst-address-list=private action=drop comment="IoT to private"
```

The `forward` chain does not protect the router itself. Limit access to its own services from IoT and guest in the `input` chain.

## Verify after each rule change

From an IoT client: the internet works, DNS works, a trusted device and the NAS do not answer, and the gateway's admin page does not open. From a guest client: the same, and another guest does not answer. From an admin device: the gateway, switch, and access points are still reachable.
