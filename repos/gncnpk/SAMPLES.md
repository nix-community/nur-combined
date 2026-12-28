# IoCs

Updated as new attempts are logged. Last updated Dec 28, 2026. Two sensors on one VPS: honeypot port 8081, plus Angie web server logs on ports 80/443.

Honeypot cumulative Dec 9-28, 2026: 2,291 likely attempts from 135 sources, through Dec 28, 2026 08:41 UTC. Web server log section below remains the Dec 9-13, 2026 backfill, 2,552 attempts from 64 sources, and is not refreshed in this update.

Representative samples from both sensors: [logs.json](logs.json). One entry per source per sensor, 199 entries sorted by attempts descending (135 honeypot, 64 nginx), `source` field distinguishes `honeypot` from `nginx` web server logs, `attempts` counts that source on that sensor.

## CVE-2026-142748, NemesIIS

### Counts
- Cumulative honeypot: 2,291 likely attempts, 135 sources, Dec 9, 2026 17:50 UTC to Dec 28, 2026 08:41 UTC
- Latest window: 719 likely attempts, Dec 23, 2026 06:20 UTC to Dec 28, 2026 08:41 UTC, 17 new sources
  - 45.86.65.107, 139 attempts, marker, Dec 26, 2026 17:57-17:58 UTC
  - 188.253.123.18, 101 attempts, marker and structural, Dec 26, 2026 09:49-11:10 UTC
  - 113.253.148.177, 58 attempts, identity and write, Dec 23, 2026 07:25-07:26 UTC
  - 95.214.181.8, 40 attempts, structural, Dec 27, 2026 09:36-09:36 UTC
  - 37.143.161.80, 35 attempts, structural, Dec 23, 2026 13:35-13:35 UTC
  - 64.224.17.21, 30 attempts, structural, Dec 28, 2026 06:22-07:24 UTC
  - 208.65.106.195, 12 attempts, nemesiis, Dec 23, 2026 18:32-18:32 UTC
  - 194.165.16.21, 7 attempts, marker and structural, Dec 28, 2026 07:00-08:41 UTC
  - 93.152.211.14, 6 attempts, structural, Dec 24, 2026 21:26-21:32 UTC
  - 107.155.15.187, 4 attempts, nemesiis, Dec 26, 2026 06:18-08:05 UTC
  - 45.148.10.125, 4 attempts, marker and structural and config, Dec 27, 2026 03:12-03:12 UTC
  - 104.234.53.197, 2 attempts, vb and structural, Dec 23, 2026 16:30-16:30 UTC
  - 155.117.15.57, 2 attempts, marker, Dec 27, 2026 19:55 UTC to Dec 28, 2026 06:12 UTC
  - 121.151.51.246, 1 attempt, marker, Dec 27, 2026 03:02 UTC
  - 121.181.101.9, 1 attempt, marker, Dec 24, 2026 05:16 UTC
  - 188.253.120.99, 1 attempt, marker, Dec 24, 2026 22:58 UTC
  - 186.247.75.236, 1 attempt, marker, Dec 28, 2026 06:17 UTC
- Top cumulative honeypot sources: 42.242.156.244 (352), 151.243.11.249 (294), 45.86.65.107 (139), 147.182.155.83 (116), 193.163.201.154 (108)

Early source IPs were reported to AbuseIPDB and Spamhaus, and listed in the OTX pulse: https://otx.alienvault.com/pulse/6b1f45fad6dccbd3f5a13ec1

### Indicators
- User-Agents:
  - `nemesiis-check/1.0 (authorized-assessment)`
  - `Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36`
  - `nemesiis-cve-2026-142748-exploit`
  - `nemesiis-cve-2026-142748-c/1.0`
  - Rotating browser User-Agents, 19 unique in one burst
  - `Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/158.0.0.0 Safari/537.36`
  - `Mozilla/5.0 (Windows NT 10.0; Win64; x64)`
- Path pattern: `/(X(A))/` + WinSxS `ASP.NETWebAdminFiles/default.aspx` or WinSxS `default.aspx` + `/..?`
- Session segment variants Dec 21, 2026, source 151.243.11.249: `/(S(A))/`, `/(F(A))/`, `/(A(A))/`, 6 attempts each, same X-Nemesiis header probe and WinSxS default.aspx traversal as `/(X(A))/`
- Marker header: `X-Marker: nemesiis-<hex>`, 8+ hex chars
- Marker header variant: `X-NxD: <hex>`, body marker `Nx-z`, attempts to leak `System.Environment.MachineName`
- Body marker variant: `NEMESIIS-RCE:` plus `Environment.MachineName`
- Header variant: `X-NemesIIS: ac`, body writes `NEMESIIS-RCE:` plus `System.Environment.MachineName`
- Header variant: `X-df7d7d: <hex>`, body writes `R414C98` plus the header value and `System.Environment.MachineName`
- Header variant, same source on repeat visit: `X-52f89f: <hex>`, body writes `RECD789` plus the header value and `System.Environment.MachineName`
- Response header variant: `X-Marker: hackedhacked`
- WinSxS versions tried, examples:
  - `x86_netfx4-aspnet_webadmin_4.0.15920.100`
  - `amd64_netfx-aspnet_webadmin_10.0.14393.0`
  - `x86_netfx4-aspnet_webadmin_4.0.9280.17035`
  - `x86_netfx4-aspnet_webadmin_4.0.15713.0`

### Malware download URLs, Dec 21, 2026

Source 42.242.156.244, certutil download-and-run payloads. Honeypot downloaded and executed nothing.

- `http://43.165.186.129/gbl27.dat`
- `http://129.226.150.206/c0`
- `http://129.226.150.206/c1`
- `http://129.226.150.206/c2`
- `http://129.226.150.206/c3`
- `http://106.55.155.84/xm4z.dat`

Automatic abuse.ch reporting submitted all six URLs to ThreatFox and URLhaus on Dec 21, 2026, status ok.

### Web server logs, ports 80/443 (Dec 9-13, 2026 backfill)

Angie access logs on the same VPS. WinSxS path attempts, counted by grep, with a one-time backfill parse for source reporting.

| Date | WinSxS hits |
| --- | ---: |
| Dec 8, 2026 and earlier | 0 |
| Dec 9, 2026 | 436 |
| Dec 10, 2026 | 30 |
| Dec 11, 2026 | 335 |
| Dec 12, 2026 | 639 |
| Dec 13, 2026 | 1,118 |

Backfill detected 2,552 attempts from 64 sources, Dec 9-13, 2026. Top sources:

- 167.99.45.48, 539 attempts
- 209.38.47.195, 539 attempts
- 188.166.64.124, 539 attempts
- 45.79.180.178, 70 attempts
- 51.158.117.72, 70 attempts
- 50.116.55.95, 52 attempts

The three 539-attempt sources look like paired scanner nodes running the same list. Below them, many sources ran standard scan units of 42, 36, or 20 attempts. Dec 10 also had a distributed single-hit cluster across 45.130.83.x and 173.239.211.x.

Other web log observations:

- User-Agent `nemesiis-go` seen, probing `/owa/` paths, X-NemesIIS header variant.
- 132.243.219.70 was seen on both sensors, honeypot and web server logs.
- Sample responses were 301 and 404. Nothing executed, no ASP.NET present on the web server.
- In the Dec 9-13 web log backfill, no X-Cmd, PowerShell, whoami, or malware download patterns. Later honeypot traffic did include malware download URLs, see above.

Reporting, one-time backfill Dec 13, 2026: all 64 web log sources reported to AbuseIPDB and added to the OTX pulse. Spamhaus accepted 59, rate-limited 5 with HTTP 429, pending retry: 103.201.134.83, 189.84.99.242, 185.81.216.244, 94.72.114.233, 146.70.201.64.

OTX pulse held about 72 IPs at the Dec 13 backfill plus the CVE indicator: https://otx.alienvault.com/pulse/6b1f45fad6dccbd3f5a13ec1

## CVE-2026-145705, IIS2Bleed

### Counts
- 0 hits in the honeypot log

### Indicators
- No indicators observed yet

## CVE-2026-105519

### Counts
- 0 hits in the honeypot log

### Indicators
- No indicators observed yet
