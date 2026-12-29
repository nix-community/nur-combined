# Contributing to NemesIIS Honeypot

Thanks for helping. This project exists so defenders can see what NemesIIS
(CVE-2026-142748) scanning actually looks like on the wire. The two most useful
contributions are sensor logs and detection improvements. Code changes are
welcome too.

## Ground rules

- **The honeypot never executes anything.** It is a low-interaction sensor.
  Contributions must not add code execution, shelling out on request data, or
  loading attacker-controlled content. If a change would make the sensor run
  something a scanner sent, it will not be merged.
- **Standard library only.** The honeypot runs on a stock Python 3 with no
  third-party dependencies. Please do not add any.
- **No malware binaries.** Never attach payload files or archives to an issue
  or pull request. Malware download URLs are welcome as defanged text only,
  for example `hxxp://203.0.113.10/payload.dat`. Hashes are welcome.
- **Redact before you share.** See the log submission section below.

## Running it locally

```bash
pipx install iis-honeypot
iis-honeypot --port 8081
```

or from a clone of this repository:

```bash
python3 iis-honeypot.py --port 8081
```

or with Docker:

```bash
docker run -p 8081:8081 gnpk/iis-honeypot
```

## Running the tests

```bash
python3 -m pytest
```

The fixtures and abuse.ch reporting tests should pass before you open a pull
request. If you add or change a detection, add a test that covers it.

## Submitting sensor logs

Running this honeypot, or seeing NemesIIS attempts in your own IIS or web
server logs? Please submit them in a pull request. More sensors means better
IoCs, counts, and detections for everyone. New payload shapes, markers,
targeted paths, and malware download URLs are especially useful.

- Run `python3 scripts/strip-private-info.py your-logs.json > cleaned.json`
  first. It redacts auth, cookie, token, and password fields and defangs URLs.
- Add one file per submission, `contributions/YYYY-MM-DD-<your-github-handle>.json`,
  so pull requests do not conflict in `logs.json`. Use the same shape as
  `logs.json`: one representative entry per source per sensor, not a raw
  multi-megabyte dump.
- Put the summary first in the pull request description: date range in UTC,
  sensor type (this honeypot, IIS, or web server logs), total likely attempts,
  unique source count, and top sources with counts.
- Each entry needs: `ts` in UTC, `src`, `attempts`, `source` (sensor),
  `method`, `path` and `decoded_path`, `headers`, `body_preview`,
  `response_status`, and `exploit_type` or likely flags if you have them.
- Only submit logs you own or are authorized to share.
- Redact secrets and personal data: API keys, `Authorization` and `Cookie`
  headers, session tokens, passwords, your own server IP and hostname,
  internal addresses, and any real user data. Attacker source IPs, paths,
  markers, and User-Agents are the point, keep those.

## Code contributions

1. Open an issue first for anything bigger than a small fix, so we can agree
   on the approach before you write code.
2. Fork, branch from `main`, and keep the change focused. One detection or one
   fix per pull request is easier to review than a bundle.
3. Match the existing style of the file you are editing. The codebase favors
   small, readable functions over clever ones.
4. Fill in the pull request template, including what you tested.
5. Only the latest version on `main` is supported, so base your work there.

## Reporting bugs and security issues

- Bugs: open an issue with the bug report template.
- Security vulnerabilities in the honeypot itself: do **not** open a public
  issue. Follow [SECURITY.md](SECURITY.md) and use GitHub private
  vulnerability reporting, or email me@gnpk.zip.

## Maintainer notes

This project has a sole maintainer, so reviews happen when time allows.
Ping the pull request if a week goes by with no response.
