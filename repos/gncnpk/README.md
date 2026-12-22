![NemesIIS banner](https://raw.githubusercontent.com/gncnpk/nemesiis-honeypot/main/nemesiis-banner.png)

Low-interaction Windows IIS / ASP.NET honeypot, built to log NemesIIS probes.

NemesIIS is CVE-2026-142748, CVSS 9.8, unauthenticated RCE in the .NET Framework ASP.NET runtime compilation, in a single HTTP request. It affects a fresh Windows IIS default site. ASP.NET Core and .NET 5+ are not affected. Microsoft fixed it in the December 2026 Patch Tuesday, restart recommended. Exploitation was observed within hours of disclosure on Dec 9, 2026.

This honeypot does not run Windows, .NET, or IIS. It emulates IIS 10.0 on a Debian host, serves the exact default IIS page, and logs every request. It never executes anything.

## Observed samples, IoCs, and logs

Blue teamers can use these to write detections, Sigma, Suricata, KQL, or Splunk rules:

- [SAMPLES.md](https://github.com/gncnpk/nemesiis-honeypot/blob/main/SAMPLES.md) - IoCs and counts, updated as new attempts are logged.
- [logs.json](https://github.com/gncnpk/nemesiis-honeypot/blob/main/logs.json) - logs, with full request, headers, and response.

### Share your logs
Run `python3 scripts/strip-private-info.py your-logs.json > cleaned.json` before submitting, it redacts auth/cookie/token/password fields and defangs URLs.


Running this honeypot, or seeing NemesIIS attempts in your own IIS or web server logs? Please submit them in a pull request. More sensors means better IoCs, counts, and detections for everyone. New payload shapes, markers, targeted paths, and malware download URLs are especially useful.

Add one file per submission, `contributions/YYYY-MM-DD-<your-github-handle>.json`, so PRs do not conflict in `logs.json`. Use the same shape as `logs.json`, one representative entry per source per sensor, not a raw multi-megabyte dump:

- Summary first, in the PR description: date range in UTC, sensor type (this honeypot, IIS, or web server logs), total likely attempts, unique source count, and top sources with counts.
- Each entry: `ts` in UTC, `src`, `attempts`, `source` (sensor), `method`, `path` and `decoded_path`, `headers`, `body_preview`, `response_status`, and `exploit_type` or likely flags if you have them.
- Only submit logs you own or are authorized to share.

Before opening the PR, redact secrets and personal data: API keys, `Authorization` and `Cookie` headers, session tokens, passwords, your own server IP and hostname, internal addresses, and any real user data. Attacker source IPs, paths, markers, and User-Agents are the point, keep those.

No malware binaries. Do not attach payload files or archives. Malware download URLs as defanged text only, for example `hxxp://203.0.113.10/payload.dat`, hashes are welcome.

## What it does

- Serves the exact default IIS page, `iisstart.htm`, 703 bytes, with the real `iisstart.png`, 960x600
- Returns `Server: Microsoft-IIS/10.0`, `X-Powered-By: ASP.NET`, `X-AspNet-Version: 4.0.30319`
- Logs every request as JSON to stdout and `/var/log/iis-honeypot.log`
- Flags likely NemesIIS / Exchange / SharePoint probes: `.aspx`, `.ashx`, `.asmx`, `/owa`, `/ecp`, `/exchange`, `/ews`, `/_layouts`, `/sharepoint`, `/aspnet_client`, `/app_code`, runtime compilation, `__VIEWSTATE`, autodiscover, PowerShell, and more
- Echoes NemesIIS scanner markers back, without running anything. Ordered fixtures in `iis_fixtures.py` cover marker and header checks, identity discovery, fake configuration and MachineKey responses, command-output checks, loader acknowledgement, webshell-write acknowledgement, a bounded fake VB parser, fake ASP.NET APIs and filesystem data, and a structural fallback for NemesIIS-shaped payloads. Injected code is never executed.
- Flags IIS2Bleed CVE-2026-145705 attempts in the log as `iis2bleed_likely`, requests for `WEB~1.CON` or a `.config` file with a Range header. Detection only, this honeypot is HTTP/1.1 only, no HTTP/2, no HTTP.sys, and has no real web.config or machineKey to leak. A `WEB~1.CON` request with a Range header returns 206 with a fake, obviously fake web.config, no real machineKey.
- Flags CVE-2026-105519 attempts in the log as `cve_2026_105519_likely`, a cookieless `/(X(A))/` segment followed by `/..?` or `/..;` without a NemesIIS payload. NemesIIS requests are excluded from this flag, they already use the same trick. A fake protected endpoint, `/admin`, normally returns 302 to `/login.aspx`, but returns 200 with a fake admin page if a 105519 bypass pattern targets admin, so the bypass is visible as a 200.
- Logs every request as JSON with `path`, `decoded_path`, `headers`, `raw_request`, `exploit_type`, `response_status`, and `response_marker`. Exploit attempts, NemesIIS, IIS2Bleed, or CVE-2026-105519, are also written in full to a rotating log, `/var/log/iis-honeypot-exploits.log`, 10 MB per file, 5 backups, so you can read full requests without sifting through every Censys / secretscan hit.
- Listens on port 8081 by default, so it does not fight a real web server on 80/443

## Install

### Docker

```bash
docker run -p 8081:8081 gnpk/iis-honeypot
# or
docker run -p 8081:8081 ghcr.io/gncnpk/iis-honeypot
```


### PyPI, any platform with Python 3

```bash
pipx install iis-honeypot
iis-honeypot --port 8081
```

Or with pip:

```bash
pip install iis-honeypot
iis-honeypot --port 8081
```

### Debian / Ubuntu, APT repository

```bash
curl -fsSL https://gncnpk.github.io/nemesiis-honeypot/apt-repo-public.asc | sudo gpg --dearmor -o /usr/share/keyrings/iis-honeypot.gpg
echo "deb [signed-by=/usr/share/keyrings/iis-honeypot.gpg] https://gncnpk.github.io/nemesiis-honeypot stable main" | sudo tee /etc/apt/sources.list.d/iis-honeypot.list
sudo apt update
sudo apt install iis-honeypot
```

Updates will come through `apt upgrade` like other packages. The APT repository root has no index page, that is normal, apt uses `dists/stable/Release`.

### Ubuntu, PPA

Ubuntu 22.04 jammy, 24.04 noble, and 26.04 resolute:

```bash
sudo add-apt-repository ppa:gnpk/iis-honeypot
sudo apt update
sudo apt install iis-honeypot
```

### Fedora / RHEL / openSUSE / Mageia / Amazon Linux, COPR

Fedora, EPEL, CentOS Stream, Mageia, and Amazon Linux:

```bash
sudo dnf copr enable gavinphratsachack/iis-honeypot
sudo dnf install iis-honeypot
```

COPR builds for Fedora 43/44/45, EPEL 9/10, CentOS Stream 9/10, Mageia 9, Amazon Linux 2023/2027, and openSUSE Leap 16.0/Tumbleweed, aarch64 and x86_64. openSUSE users add the COPR repository file for their release from the [COPR project page](https://copr.fedorainfracloud.org/coprs/gavinphratsachack/iis-honeypot/) with zypper, then install `iis-honeypot`.

### Snap Store, Ubuntu and other snapd distros

```bash
sudo snap install iis-honeypot --edge
```

Config and logs are in `$SNAP_DATA`, `/var/snap/iis-honeypot/current/` on most systems. The snap runs as a daemon on port 8081, reporting off by default.

### Homebrew, macOS and Linuxbrew

```bash
brew tap gncnpk/iis-honeypot https://github.com/gncnpk/nemesiis-honeypot
brew trust gncnpk/iis-honeypot
brew install iis-honeypot
brew services start iis-honeypot
```

### Windows, Scoop

```powershell
scoop bucket add iis-honeypot https://github.com/gncnpk/nemesiis-honeypot
scoop install iis-honeypot
iis-honeypot --port 8081
```

Requires Python, Scoop installs it as a dependency. Set `log_path` in your config to a writable Windows path.

Windows executable, no Python needed: download `iis-honeypot-windows.zip` from the [latest release](https://github.com/gncnpk/nemesiis-honeypot/releases/latest), unzip, run `iis-honeypot.exe --port 8081`.

Winget submission is pending review, [microsoft/winget-pkgs#503812](https://github.com/microsoft/winget-pkgs/pull/503812). Chocolatey submission is in moderation. Conda-forge submission is pending review, [conda-forge/staged-recipes#36099](https://github.com/conda-forge/staged-recipes/pull/36099).

### Nix / NixOS

```bash
nix run github:gncnpk/nemesiis-honeypot -- --port 8081
nix profile install github:gncnpk/nemesiis-honeypot
```

Also packaged for the [Nix User Repository](https://github.com/nix-community/NUR) as `nur.repos.gncnpk.iis-honeypot` (registration pending). The NUR expression lives in `packaging/nur/iis-honeypot.nix`, exposed through the root `default.nix`.

NixOS module:

```nix
{
  inputs.iis-honeypot.url = "github:gncnpk/nemesiis-honeypot";
  # in your NixOS configuration:
  imports = [ inputs.iis-honeypot.nixosModules.default ];
  services.iis-honeypot = {
    enable = true;
    port = 8081;
    openFirewall = false;
  };
}
```

### Manual packages

Download the package for your distro and `SHA256SUMS` from the [latest release](https://github.com/gncnpk/nemesiis-honeypot/releases/latest), verify, then install:

```bash
sha256sum -c SHA256SUMS
sudo apt install ./iis-honeypot_1.0.3_all.deb        # Debian / Ubuntu
sudo dnf install ./iis-honeypot-1.0.3-1.noarch.rpm   # Fedora / RHEL
sudo apk add --allow-untrusted ./iis-honeypot_1.0.3_noarch.apk  # Alpine
```

Alpine aports, MacPorts, and Guix submissions are pending review. Gentoo ebuild is in `packaging/gentoo/` for your own overlay, GURU declined it as out of scope. Void template is in `packaging/void/` for a Void user to adopt, Void declined upstream-maintained submission. Arch AUR registration is currently closed, PKGBUILD is in `packaging/arch/PKGBUILD`. FreeBSD port files are in `packaging/freebsd/`, submission pending account confirmation.

### From source

```bash
git clone https://github.com/gncnpk/nemesiis-honeypot.git
cd nemesiis-honeypot
python3 iis-honeypot.py
```

Requires Python 3, standard library only.

## Config

Copy the example and edit it. The script looks for a config file in this order: `--config <path>`, `/etc/iis-honeypot.conf`, then `./iis-honeypot.conf`. Everything is optional, unset values use the built-in defaults.

```
cp iis-honeypot.conf.example /etc/iis-honeypot.conf
```

```
python3 iis-honeypot.py --config /etc/iis-honeypot.conf
```

`iis-honeypot.conf.example` has every option with a comment:

```
[server]
host = 0.0.0.0
port = 8081
log_path = /var/log/iis-honeypot.log

[reporting]
enabled = false
dedup_seconds = 86400
abuseipdb_api_key =
spamhaus_api_key =
otx_api_key =
otx_pulse_id =
otx_state_file = /var/log/iis-honeypot-otx-state.json
abusech_auth_key =
abusech_state_file = /var/log/iis-honeypot-abusech-state.json
```

Environment variables override the config file, and command-line flags override both. So `HONEYPOT_REPORTING=1` or `--enable-reporting` turns reporting on even if the config says `enabled = false`, and `--port 8081` wins over the config port.

## Automated reporting

Off by default. Turn it on in the config file, or with `HONEYPOT_REPORTING=1` / `--enable-reporting`, plus an API key for each service you want to use.

- AbuseIPDB: `POST https://api.abuseipdb.com/api/v2/report`, categories 21 (Web App Attack) and 15 (Hacking). Get a key at https://www.abuseipdb.com/account/api
- Spamhaus Threat Intel Community: `POST https://submit.spamhaus.org/portal/api/v1/submissions/add/ip`, threat type `attack`. Create an account at https://submit.spamhaus.org, then Account, API Key Creation.
- abuse.ch URLhaus and ThreatFox: one Auth-Key from https://auth.abuse.ch. Log in once at https://urlhaus.abuse.ch/login/ and https://threatfox.abuse.ch/login/ first. When a real exploit payload tries to download a payload, the URL is submitted to URLhaus as `malware_download` and ThreatFox as `payload_delivery` / `url`, malware `unknown`, 90% confidence. Scanner attribution URLs in User-Agent and Referer are excluded. Submitted URLs are remembered in `abusech_state_file`, default `/var/log/iis-honeypot-abusech-state.json`, so restarts do not resubmit them.
- AlienVault OTX: one singular public pulse, TLP white, tagged with MITRE ATT&CK T1190 (Exploit Public-Facing Application) and T1595.002 (Vulnerability Scanning) and carrying a CVE-2026-142748 indicator when created. The first report creates the pulse with `POST https://otx.alienvault.com/api/v1/pulses/create`, later reports append the source IP to that same pulse with `PATCH https://otx.alienvault.com/api/v1/pulses/<id>`. Set `otx_pulse_id` to append to an existing pulse instead. If it is blank, the created pulse ID is saved in `otx_state_file`, default `/var/log/iis-honeypot-otx-state.json`, so restarts keep using the same pulse. The state file also records which IPs are already in the pulse, seeded from the pulse itself on first use, so an IP is never appended twice, even after a restart or past the 24 hour dedup window. That directory must be writable by the honeypot user. Get a key from your OTX account settings at https://otx.alienvault.com.

What gets reported, and what does not:
- Reported: only a real exploit attempt. NemesIIS, a request with a `nemesiis-` marker, `HttpContext.Current.Response` injection, or a WinSxS `ASP.NETWebAdminFiles/default.aspx` path. IIS2Bleed, a request for `WEB~1.CON` or a `.config` file with a Range header. CVE-2026-105519, a cookieless `/(X(A))/` segment followed by `/..?` without a NemesIIS payload. Once per IP per exploit type per 24 hours, so a 22-request burst in 2 seconds is one report, not 22.
- Report text, same for all services, changes by exploit type: NemesIIS is `NemesIIS CVE-2026-142748 exploit attempt against IIS honeypot, marker nemesiis-<hex>`, marker omitted if none. IIS2Bleed is `IIS2Bleed CVE-2026-145705 exploit attempt against IIS honeypot`. CVE-2026-105519 is `IIS CVE-2026-105519 exploit attempt against IIS honeypot`. The full request path is not sent, it stays in the local log. Dedup is once per IP per exploit type per 24 hours, so an IP doing NemesIIS and then IIS2Bleed gets reported for both.
- Not reported: plain `.aspx` 404s, Censys 404 tests, generic secretscan sweeps, or private / localhost addresses.
- Reports run in a background thread, they never block the HTTP response. Success and failure are logged as JSON, look for `"report": "abuseipdb"`, `"report": "spamhaus"`, `"report": "otx"`, `"report": "urlhaus"`, or `"report": "threatfox"` in the log.
- A submission is not a guaranteed blocklist entry. AbuseIPDB and Spamhaus review it against their own criteria.

Never put an API key in the script itself. Put it in `/etc/iis-honeypot.conf`, with `chmod 600` on that file, or in the systemd unit as an `Environment=` line.

## Run it

```
python3 iis-honeypot.py --port 8081
```

Test:
```
curl -i http://127.0.0.1:8081/
curl -i http://127.0.0.1:8081/default.aspx
curl -i http://127.0.0.1:8081/iisstart.png
```

Test the marker echo, use any hex value:
```
curl -i "http://127.0.0.1:8081/test%20nemesiis-aa5bd392/default.aspx"
```
That should return `200` and `X-Marker: nemesiis-aa5bd392`.

Logs:
```
tail -f /var/log/iis-honeypot.log
```

## systemd

One-time, as root, because the unit runs as `nobody`:
```
touch /var/log/iis-honeypot.log && chown nobody:nogroup /var/log/iis-honeypot.log
```

`/etc/systemd/system/iis-honeypot.service`:
```
[Unit]
Description=IIS NemesIIS honeypot
After=network.target

[Service]
ExecStart=/usr/bin/python3 /usr/local/bin/iis-honeypot.py --config /etc/iis-honeypot.conf
Restart=always
RestartSec=5
User=nobody
Group=nogroup
# Optional, if you do not want keys in the config file:
# Environment=ABUSEIPDB_API_KEY=
# Environment=SPAMHAUS_API_KEY=
# Environment=OTX_API_KEY=

[Install]
WantedBy=multi-user.target
```

```
systemctl enable --now iis-honeypot
journalctl -u iis-honeypot -f
```

## Files

- `iis-honeypot.py` - the honeypot server, Python 3.10+ stdlib only, no dependencies
- `iis_fixtures.py` - ordered low-interaction response fixtures, keep beside `iis-honeypot.py`
- `iis-honeypot.conf.example` - default config file, copy to `/etc/iis-honeypot.conf` and edit
- `iisstart.png` - the real IIS 10 default page image, 960x600, Microsoft. The honeypot loads it from disk if present, otherwise it falls back to a 1x1 placeholder.
- `SAMPLES.md` - IoCs and counts from this honeypot, updated as new attempts are logged
- `logs.json` - logs, with full request, headers, and response
- `SECURITY.md` - how to report vulnerabilities in this project
- `LICENSE` - MIT license
- `NOTICE` - Microsoft copyright carve-out for the IIS default page assets
- `iis-honeypot.1` - man page
- `nfpm.yaml` - package definition for .deb, .rpm, and .apk builds
- `packaging/` - systemd unit, install scripts, and distro packaging for Arch, Fedora, Alpine, Debian, Homebrew, Scoop, winget, conda, Chocolatey, MacPorts, Gentoo, Void, FreeBSD, and Guix
- `snap/` - Snap Store packaging
- `Formula/` - Homebrew formula, single-repo tap
- `pyproject.toml` and `iis_honeypot/` - PyPI packaging
- `apt-repo-public.asc` - public key for the APT repository

## Safety

Low-interaction only. No Windows, no .NET, no code execution. It only logs requests. Do not forward 80/443 to it, keep it on a non-standard port, and do not run it as root if you can avoid it.

## License

MIT. See `LICENSE`.

One exception: `iisstart.png` and the default IIS start page markup
embedded in the script are copyright Microsoft Corporation, reproduced
for honeypot fidelity and defensive research. They are not covered by
the MIT license. See `NOTICE`.
