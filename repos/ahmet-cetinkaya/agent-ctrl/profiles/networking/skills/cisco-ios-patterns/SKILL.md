---
name: cisco-ios-patterns
description: Cisco IOS and IOS-XE review patterns for show commands, config hierarchy, wildcard masks, ACL placement, interface hygiene, and safe change-window verification. Use when reviewing an IOS or IOS-XE change, or choosing read-only commands to troubleshoot a Cisco device.
metadata:
  origin: community
---

# Cisco IOS Patterns

Collect evidence with `show` commands and propose configuration as text for review. Do not enter configuration mode, save, reload, or clear anything unless the user approved that exact change.

## Change sequence

1. Capture the current state of exactly what the change touches.
2. Review the candidate configuration against it, and write the rollback commands.
3. Confirm console or out-of-band access. For a risky remote change, schedule `reload in 10` first, and `reload cancel` after the checks pass.
4. Apply the smallest change, and compare the state with step 1.
5. Save (`copy running-config startup-config`) only after the checks pass. Until then a reload is the rollback.

## Traps

- ACLs and OSPF or EIGRP `network` statements take a **wildcard** mask: `/24` is `0.0.0.255`. A subnet mask there matches the wrong hosts.
- An ACL ends with an implicit deny. Before you apply one, check the direction (`in` or `out`) and the permits for management, routing protocols, DNS, and NTP.
- An applied ACL that does not exist permits everything until its first entry adds the implicit deny. Editing an ACL that is in use takes effect line by line.
- `switchport trunk allowed vlan 30` **replaces** the list. Use `add`.
- Do not test reachability by removing an ACL or authentication. Read hit counters and logs.
- `show running-config` contains secrets and topology. Collect only the section you need: `show running-config | section router bgp`.

## Evidence per change

| Change | Compare before and after |
| --- | --- |
| Interface | `show interfaces <if>`, `show interfaces status`, `show logging \| include <if>` |
| VLAN or trunk | `show interfaces trunk`, `show vlan brief`, `show spanning-tree vlan <id>` |
| Routing | neighbor state, `show ip route <prefix>`, `show ip protocols` |
| ACL | `show ip access-lists <name>` counters from a planned test source |

See also: `network-config-validation`, `network-interface-health`.
