---
name: network-bgp-diagnostics
description: Diagnostics-only BGP troubleshooting patterns for neighbor state, route exchange, prefix policy, AS path inspection, and safe evidence collection. Use when a BGP session is down or flapping, or when expected prefixes are missing.
metadata:
  origin: community
---

# BGP Diagnostics

Read-only by default. Clearing a session, changing policy, timers, or authentication, and enabling stored received routes all affect routing: propose them, and run them only in an approved change. Prefer a route refresh or soft reset to a hard reset.

## Triage

1. Name the neighbor, VRF, address family, and both ASNs. Use the commands of that address family; do not assume global IPv4 unicast.
2. Read the state and the **last reset reason** in `show bgp neighbors <peer>`, and the log, before you touch anything.
3. If the session is down, check transport. If it is up, check policy.

| State | Look at |
| --- | --- |
| Idle | Shut down, no route to the peer, or backoff after an error |
| Active or Connect | TCP 179 does not complete: route, source address, ACL, remote side not configured. `Active` does not mean that the remote is down |
| OpenSent or OpenConfirm | TCP works: ASN, authentication, capabilities, timers |
| Established, zero prefixes | Inbound policy, address family not activated, or the peer sends nothing |
| Established, then drops | Hold timer, max-prefix, or an MTU problem when it fails on large updates |

## Transport

```text
show ip route <peer>
ping <peer> source <local-source>
show tcp brief | include <peer>
```

For a loopback peer, both sides need a route to the other loopback, the right `update-source`, and `ebgp-multihop` when it is eBGP.

## Policy and routes

```text
show bgp neighbors <peer> advertised-routes
show bgp neighbors <peer> routes
show bgp <prefix>
show route-map <name>
show ip prefix-list <name>
```

- `routes` shows what passed inbound policy. `received-routes` needs soft reconfiguration, so an empty or rejected result does not prove that the peer sent nothing.
- `show bgp <prefix>` gives the reason that a path is not best, for example an inaccessible next hop.
- In an AS-path regex use `_65001_`; plain `65001` also matches longer ASNs.

## Report

The neighbor and address family, the state and last reset reason, the evidence, the most likely cause, and the proposed change with its rollback. Keep the raw output, because the summary format differs per platform.
