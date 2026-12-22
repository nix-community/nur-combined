---
name: network-config-validation
description: Pre-deployment checks for router and switch configuration, including dangerous commands, duplicate addresses, subnet overlaps, stale references, management-plane risk, and IOS-style security hygiene. Use when reviewing a router or switch configuration before it is deployed, or writing a pre-flight check for one.
metadata:
  origin: community
---

# Network Config Validation

A pre-flight review of a candidate configuration, by reading or by script. It finds warnings. It does not prove that a configuration is correct, so say what you could not check. Repeat no secret from the configuration in the report.

## Order

1. **Destructive commands:** `reload`, `erase`, `format`, `write erase`, `no router ...`, `no interface ...`, `no vlan ...`, `default interface ...`, `crypto key zeroize`, `aaa new-model`. Also `switchport trunk allowed vlan` without `add`, which replaces the list.
2. **Lockout:** does the change touch the path, ACL, VTY, AAA, or VLAN that the operator is connected through? Is there out-of-band access and a rollback?
3. **Management exposure:** Telnet on VTY, no inbound `access-class`, no `exec-timeout`, HTTP server on, SNMPv1 or v2c communities (prefer v3 `authPriv`), `enable password` or `username ... password` instead of `secret`.
4. **Addresses:** duplicate IPs, overlapping subnets within one VRF, and a mask that does not match the peer. The same subnet in two VRFs is not an error.
5. **References:** every ACL, route-map, prefix-list, and VRF that is used is also defined, and unused definitions are listed. An undefined ACL on an interface permits everything.
6. **Hygiene:** NTP, log timestamps, a remote log host, interface descriptions. These are warnings, not blockers.

## If you write a checker

- Use a configuration parser (`ciscoconfparse2`, Batfish) when the project can add one. Regular expressions are enough only for single-line checks.
- Compare within a block (`interface`, `line vty`, `router bgp`), so that a check does not match a line in the next section.
- Use the `ipaddress` module for overlaps.
- As a gate before Netmiko, NAPALM, or Ansible: fail closed on items 1 to 3, and warn on the rest.

## Report

Per finding: line, command, risk, fix, and whether it blocks. End with the rollback commands and the checks to run after the change.
