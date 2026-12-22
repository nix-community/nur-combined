---
name: network-interface-health
description: Diagnose interface errors, drops, CRCs, duplex mismatches, flapping, speed negotiation issues, and counter trends on routers, switches, and Linux hosts. Use when a link has packet loss, errors, drops, flaps, or lower speed than expected.
metadata:
  origin: community
---

# Network Interface Health

The trend counts, not the total. Save a baseline, wait a known interval, read again, and compare. Do this on **both ends** of the link. Do not clear counters before the baseline is saved.

```text
show interfaces <if>
show interfaces <if> counters errors
show logging | include <if>
```

```bash
ip -s link show <if>
ethtool <if>        # negotiated speed and duplex
ethtool -S <if>     # driver counters
```

## Reading the counters

| Rising counter | Likely cause | Next step |
| --- | --- | --- |
| CRC, input errors | Cable, dirty fiber, optic, or a duplex mismatch. The fault is in the signal that arrives at this side | Swap the patch cable or optic, then compare again |
| Late collisions, runts | Duplex mismatch | Set both sides to auto, or fix both sides |
| Giants | MTU mismatch | Compare the MTU along the path |
| Output drops | Congestion or a QoS policy, not the cable | Compare the rate with the capacity, and read the queue counters |
| Input drops | Bursts, or the CPU of the device | Check CPU and the traffic type |
| Resets, flaps | Optic, power, driver, or keepalive | Match the timestamps in the log on both ends |

- Never set one side to a fixed speed and the other to auto: the auto side falls back to half duplex.
- If the link is clean and still slow, compare a wired and a wireless client, then the gateway CPU, before you blame the provider.
- When you parse `show interfaces`, cut the text from one interface header to the next. A fixed character window assigns counters to the wrong port.

## Report

The interface on both ends, the interval, the increase per counter, the cause you conclude, and the one part to replace or change first.
