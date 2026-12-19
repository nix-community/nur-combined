#!/usr/bin/env python3
"""Low-interaction IIS honeypot. Requires Python 3.10+ and iis_fixtures.py."""

from __future__ import annotations

import argparse
import configparser
import datetime as dt
import ipaddress
import json
import os
import re
import socket
import threading
import time
from functools import partial
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from logging.handlers import RotatingFileHandler
from pathlib import Path
from urllib.parse import unquote, urlencode, urlparse
from urllib.request import Request as URLRequest
from urllib.request import urlopen

from iis_fixtures import Reply, Request, find_fixture


HTML = "text/html; charset=utf-8"
MAX_BODY = 1024 * 1024
READ_TIMEOUT = 10
HERE = Path(__file__).resolve().parent
DEFAULT_LOG = "/var/log/iis-honeypot.log"
DEFAULT_DETECTIONS = "/var/log/iis-honeypot-exploits.log"
DEFAULT_OTX_STATE = "/var/log/iis-honeypot-otx-state.json"
DEFAULT_ABUSECH_STATE = "/var/log/iis-honeypot-abusech-state.json"
OTX_BASE = "https://otx.alienvault.com/api/v1/pulses"

SUSPICIOUS = (
    ".aspx", ".ashx", ".asmx", ".axd", ".config", "web~1", "/owa",
    "/ecp", "/exchange", "/ews", "/_layouts", "/sharepoint", "/sites/",
    "/aspnet_client", "/app_code", "/bin/", "runtime", "compil",
    "__viewstate", "autodiscover", "powershell", "/api/",
)


def load_settings():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--host")
    parser.add_argument("--port", type=int)
    parser.add_argument("--config")
    parser.add_argument("--enable-reporting", action="store_true")
    args = parser.parse_args()

    cfg = configparser.ConfigParser(interpolation=None)
    paths = (
        [Path(args.config)]
        if args.config
        else [Path("/etc/iis-honeypot.conf"), Path("iis-honeypot.conf")]
    )
    selected = next((p for p in paths if p.is_file()), None)
    if args.config and selected is None:
        parser.error(f"config not found: {args.config}")

    try:
        if selected:
            with selected.open(encoding="utf-8") as f:
                cfg.read_file(f)

        def setting(key, default=""):
            return os.environ.get(
                key.upper(),
                cfg.get("reporting", key, fallback=default),
            ).strip()

        env_enabled = os.environ.get("HONEYPOT_REPORTING")
        if env_enabled is None:
            enabled = cfg.getboolean("reporting", "enabled", fallback=False)
        else:
            enabled = env_enabled.strip().lower() in {"1", "true", "yes", "on"}

        port = args.port
        if port is None:
            port = cfg.getint("server", "port", fallback=8080)
        if not 0 <= port <= 65535:
            parser.error("port must be between 0 and 65535")

        return {
            "host": args.host or cfg.get("server", "host", fallback="0.0.0.0"),
            "port": port,
            "log": cfg.get("server", "log_path", fallback=DEFAULT_LOG),
            "detections": cfg.get(
                "server", "exploit_log_path", fallback=DEFAULT_DETECTIONS
            ),
            "enabled": args.enable_reporting or enabled,
            "dedup": cfg.getint("reporting", "dedup_seconds", fallback=86400),
            "abuseipdb": setting("abuseipdb_api_key"),
            "spamhaus": setting("spamhaus_api_key"),
            "otx": setting("otx_api_key"),
            "pulse": setting("otx_pulse_id"),
            "state": setting("otx_state_file", DEFAULT_OTX_STATE),
            "abusech": setting("abusech_auth_key"),
            "abusech_state": setting(
                "abusech_state_file", DEFAULT_ABUSECH_STATE
            ),
        }
    except (OSError, ValueError, configparser.Error) as exc:
        parser.error(str(exc))


class EventLog:
    def __init__(self, settings):
        self.lock = threading.Lock()
        self.main_path = Path(settings["log"])
        self.detections = None
        for path in (settings["detections"], "iis-honeypot-exploits.log"):
            try:
                self.detections = RotatingFileHandler(
                    path,
                    maxBytes=10 * 1024 * 1024,
                    backupCount=5,
                    encoding="utf-8",
                )
                break
            except OSError:
                continue

    def write(self, event, *, detection=False):
        import logging

        event = dict(event)
        event["ts"] = dt.datetime.now(dt.timezone.utc).isoformat()
        line = json.dumps(event, ensure_ascii=True)
        with self.lock:
            print(line, flush=True)
            for path in (self.main_path, Path("iis-honeypot.log")):
                try:
                    with path.open("a", encoding="utf-8") as f:
                        f.write(line + "\n")
                    break
                except OSError:
                    continue
            if detection and self.detections:
                record = logging.LogRecord(
                    "detections", logging.INFO, "", 0, line, (), None
                )
                self.detections.handle(record)


def indicators(target, headers, body):
    path = target.casefold()
    text = path + "\n" + body.decode("utf-8", "replace").casefold()
    hits = [word for word in SUSPICIOUS if word in text]

    short_name = "web~1" in path
    ranged_config = bool(headers.get("Range")) and (
        "web.config" in path or path.endswith(".config")
    )
    bleed = short_name or ranged_config
    equivalence = (
        "/(x(a))/" in path
        and "/.." in path
        and not any(s in path for s in ("nemesiis-", "winsxs", "httpcontext"))
    )
    kind = None
    if (
        "nemesiis-" in text
        or "httpcontext.current.response" in text
        or ("asp.netwebadminfiles" in text and "default.aspx" in text)
    ):
        kind = "nemesiis"
    elif bleed:
        kind = "iis2bleed"
    elif equivalence:
        kind = "cve-2026-105519"
    return hits, bleed, equivalence, kind


def api_request(url, *, method, headers, data=None):
    req = URLRequest(url, headers=headers, data=data, method=method)
    with urlopen(req, timeout=10) as response:
        return response.status, response.read()


DOWNLOAD_CONTEXT = (
    "downloadfile", "downloadstring", "webclient", "invoke-webrequest",
    "invoke-expression", "certutil", "bitsadmin", "start-process",
    "curl ", "wget ", "powershell",
)
PAYLOAD_SUFFIXES = (
    ".exe", ".dll", ".ps1", ".bat", ".cmd", ".vbs", ".js", ".hta", ".msi",
)


def download_urls(target, headers, body):
    """Extract payload-delivery URLs from an exploit request.

    User-Agent, Referer, and Host are excluded so scanner attribution URLs
    are never submitted as malware. A URL needs download/execute context or
    a payload-file suffix.
    """
    selected_headers = "\n".join(
        str(value) for name, value in headers
        if name.casefold() not in {"user-agent", "referer", "host"}
    )
    text = unquote(
        target + "\n" + selected_headers + "\n"
        + body.decode("utf-8", "replace")
    )
    lowered = text.casefold()
    has_context = any(token in lowered for token in DOWNLOAD_CONTEXT)
    found = []
    for match in re.finditer(r"https?://[^\s\"'<>\)\]}]+", text, re.I):
        url = match[0].rstrip(".,;:")
        parts = urlparse(url)
        if parts.scheme not in {"http", "https"} or not parts.hostname:
            continue
        host = parts.hostname.casefold()
        if host in {"localhost"} or host.endswith(".local"):
            continue
        try:
            if not ipaddress.ip_address(host).is_global:
                continue
        except ValueError:
            if "." not in host:
                continue
        if not has_context and not parts.path.casefold().endswith(
            PAYLOAD_SUFFIXES
        ):
            continue
        if url not in found:
            found.append(url)
    return found


class Reporter:
    """Optional external reporting, independent of fixture selection."""

    def __init__(self, settings, log):
        self.cfg = settings
        self.log = log
        self.seen = {}
        self.lock = threading.Lock()
        self.otx_lock = threading.Lock()
        self.abusech_lock = threading.Lock()
        self.slots = threading.BoundedSemaphore(4)

    def submit(self, ip, kind, target, headers=(), body=b""):
        if not self.cfg["enabled"] or not kind:
            return
        services = [
            name for name in ("abuseipdb", "spamhaus", "otx")
            if self.cfg[name]
        ]
        urls = (
            download_urls(target, headers, body)
            if self.cfg.get("abusech") else []
        )
        if not services and not urls:
            return
        try:
            if not ipaddress.ip_address(ip).is_global:
                return
        except ValueError:
            return

        now = time.monotonic()
        with self.lock:
            self.seen = {
                key: expiry for key, expiry in self.seen.items()
                if expiry > now
            }
            key = (ip, kind)
            ip_due = bool(services and key not in self.seen)
            if not ip_due and not urls:
                return
            if not self.slots.acquire(blocking=False):
                return
            if ip_due:
                self.seen[key] = now + max(0, self.cfg["dedup"])

        comment = f"IIS honeypot observed a request matching {kind} indicators"
        if kind == "nemesiis":
            marker = re.search(r"nemesiis-([0-9a-f]{8,64})", target, re.I)
            if marker:
                comment += f", marker nemesiis-{marker[1].lower()}"
        threading.Thread(
            target=self._worker,
            args=(services if ip_due else [], ip, kind, comment, urls),
            daemon=True,
        ).start()

    def _worker(self, services, ip, kind, comment, urls=()):
        try:
            for service in services:
                event = {"report": service, "src": ip, "exploit_type": kind}
                try:
                    status = self._send(service, ip, comment)
                    event["status"] = "skipped" if status is None else "ok"
                    if status is not None:
                        event["http_status"] = status
                except Exception as exc:
                    event.update(status="failed", error=str(exc)[:200])
                self.log.write(event)
            for url in urls:
                self._abusech(ip, kind, url)
        finally:
            self.slots.release()

    def _abusech(self, ip, kind, url):
        with self.abusech_lock:
            state_path = Path(self.cfg["abusech_state"])
            try:
                state = json.loads(state_path.read_text(encoding="utf-8"))
                known = set(state.get("urls", []))
            except (FileNotFoundError, ValueError, AttributeError):
                known = set()
            if url in known:
                return
            headers = {
                "Auth-Key": self.cfg["abusech"],
                "Content-Type": "application/json",
                "Accept": "application/json",
            }
            submissions = (
                ("urlhaus", "https://urlhaus.abuse.ch/api/", {
                    "anonymous": "0",
                    "submission": [{
                        "url": url,
                        "threat": "malware_download",
                        "tags": ["nemesiis", "cve-2026-142748", "exe"],
                    }],
                }),
                ("threatfox", "https://threatfox-api.abuse.ch/api/v1/", {
                    "query": "submit_ioc",
                    "threat_type": "payload_delivery",
                    "ioc_type": "url",
                    "malware": "unknown",
                    "confidence_level": 90,
                    "is_compromised": "False",
                    "reference": (
                        "https://github.com/gncnpk/nemesiis-honeypot"
                    ),
                    "comment": (
                        f"IIS honeypot {kind} exploit from {ip} attempted "
                        "to download and execute this payload URL. "
                        "Honeypot did not download or execute it."
                    ),
                    "anonymous": 0,
                    "tags": ["nemesiis", "cve-2026-142748", "iis"],
                    "iocs": [url],
                }),
            )
            completed = True
            for service, endpoint, payload in submissions:
                event = {
                    "report": service, "src": ip,
                    "exploit_type": kind, "url": url,
                }
                try:
                    status, raw = api_request(
                        endpoint, method="POST", headers=headers,
                        data=json.dumps(payload).encode(),
                    )
                    text = raw.decode("utf-8", "replace")
                    event["http_status"] = status
                    if "already_known" in text:
                        event["status"] = "already_known"
                    elif '"duplicated"' in text and url in text:
                        event["status"] = "duplicated"
                    elif service == "threatfox":
                        result = json.loads(text)
                        if result.get("query_status") != "ok":
                            raise RuntimeError(text[:200])
                        event["status"] = "ok"
                    elif "user_unknown" in text or "error" in text.lower():
                        raise RuntimeError(text[:200])
                    else:
                        event["status"] = "ok"
                except Exception as exc:
                    completed = False
                    event.update(status="failed", error=str(exc)[:200])
                self.log.write(event)
            if completed:
                known.add(url)
                state_path.parent.mkdir(parents=True, exist_ok=True)
                temp = state_path.with_suffix(state_path.suffix + ".tmp")
                temp.write_text(
                    json.dumps({"urls": sorted(known)}), encoding="utf-8"
                )
                temp.chmod(0o600)
                temp.replace(state_path)

    def _send(self, service, ip, comment):
        if service == "otx":
            return self._otx(ip, comment)
        if service == "abuseipdb":
            url = "https://api.abuseipdb.com/api/v2/report"
            headers = {"Key": self.cfg[service], "Accept": "application/json"}
            data = urlencode(
                {"ip": ip, "categories": "21,15", "comment": comment}
            ).encode()
        else:
            url = "https://submit.spamhaus.org/portal/api/v1/submissions/add/ip"
            headers = {
                "Authorization": "Bearer " + self.cfg[service],
                "Content-Type": "application/json",
            }
            data = json.dumps({
                "threat_type": "attack",
                "reason": comment[:255],
                "source": {"object": ip},
            }).encode()
        status, _ = api_request(url, method="POST", headers=headers, data=data)
        return status

    def _otx_api(self, method, url, payload=None):
        parts = urlparse(url)
        if (
            parts.scheme != "https"
            or parts.netloc != "otx.alienvault.com"
            or not parts.path.startswith("/api/v1/pulses/")
        ):
            raise ValueError("unexpected OTX API URL")
        headers = {
            "X-OTX-API-KEY": self.cfg["otx"],
            "Accept": "application/json",
            "Content-Type": "application/json",
        }
        data = None if payload is None else json.dumps(payload).encode()
        status, raw = api_request(
            url, method=method, headers=headers, data=data
        )
        return status, json.loads(raw) if raw else {}

    def _otx(self, ip, comment):
        state_path = Path(self.cfg["state"])
        indicator = {
            "indicator": ip,
            "type": "IPv6" if ":" in ip else "IPv4",
            "description": comment,
            "role": "scanning_host",
        }
        with self.otx_lock:
            try:
                state = json.loads(state_path.read_text(encoding="utf-8"))
            except FileNotFoundError:
                state = {}

            pulse = self.cfg["pulse"] or state.get("pulse_id", "")
            if pulse:
                if not re.fullmatch(r"[A-Za-z0-9_-]+", pulse):
                    raise ValueError("invalid OTX pulse ID")
                url = f"{OTX_BASE}/{pulse}"
                if (
                    pulse == state.get("pulse_id")
                    and isinstance(state.get("indicators"), list)
                ):
                    known = set(state["indicators"])
                else:
                    known = set()
                    page = url + "/indicators?limit=1000&include_inactive=0"
                    while page:
                        _, result = self._otx_api("GET", page)
                        for item in result.get("results", []):
                            if item.get("type") in {"IPv4", "IPv6"}:
                                known.add(item["indicator"])
                        page = result.get("next")
                status = None
                if ip not in known:
                    status, _ = self._otx_api(
                        "PATCH", url, {"indicators": {"add": [indicator]}}
                    )
            else:
                known = set()
                status, result = self._otx_api(
                    "POST",
                    OTX_BASE + "/create",
                    {
                        "name": "IIS honeypot observed sources",
                        "description": (
                            "Request indicators observed by a low-interaction "
                            "honeypot; not proof of successful exploitation."
                        ),
                        "public": True,
                        "TLP": "white",
                        "tags": ["honeypot", "IIS"],
                        "indicators": [indicator],
                    },
                )
                pulse = result.get("id") or result.get("pulse_id")
                if not pulse:
                    raise RuntimeError("OTX returned no pulse ID")

            known.add(ip)
            state_path.parent.mkdir(parents=True, exist_ok=True)
            temp = state_path.with_suffix(state_path.suffix + ".tmp")
            temp.write_text(
                json.dumps({"pulse_id": pulse, "indicators": sorted(known)}),
                encoding="utf-8",
            )
            temp.replace(state_path)
            return status


def page(title, content):
    # All arguments are local constants, never request data.
    return (
        "<!doctype html><html><head>"
        f"<title>{title}</title></head><body>{content}</body></html>"
    ).encode()


VIEWSTATE = (
    "/wEPDwULLTE2MzM3NzA5MzBkGAEFEcmlnaW5hbA8WAh4HVmlzaWJsZWhk"
    "ZAIJDxYCHgRUZXh0BQxEZWZhdWx0QXNweGRk"
)
EVENTVALIDATION = (
    "/wEdAAVl9KzQ4u7v8w9x0y1z2a3b4c5d6e7f8g9h0i1j2k3l4m5n6o7p8q9"
    "r0s1t2u3v4w5x6y7z8a9b0c1d2e3f4g5h6"
)
HOME = page(
    "IIS Windows Server",
    '<link rel="stylesheet" href="/iisstart.css">'
    '<img src="/iisstart.png" alt="IIS" width="960" height="600">',
)
CSS = (
    b"body{background:#0072c6;color:white;margin:0;text-align:center;"
    b"font-family:Segoe UI,Arial,sans-serif}img{border:none}"
)
ASPX = page(
    "Default",
    '<form method="post" action="./Default.aspx" id="form1">'
    '<input type="hidden" name="__EVENTTARGET" value="">'
    '<input type="hidden" name="__EVENTARGUMENT" value="">'
    f'<input type="hidden" name="__VIEWSTATE" value="{VIEWSTATE}">'
    f'<input type="hidden" name="__EVENTVALIDATION" value="{EVENTVALIDATION}">'
    "<h1>Default</h1></form>",
)


def login_page(title, action):
    return page(
        title,
        f'<h1>{title}</h1><form method="post" action="{action}">'
        '<label>Username: <input name="username"></label><br>'
        '<label>Password: <input type="password" name="password"></label><br>'
        '<input type="submit" value="Sign in"></form>',
    )


LOGIN = login_page("Login", "/login.aspx")
OWA = login_page("Outlook Web App", "/owa/auth/logon.aspx")
ADMIN = page("Admin", "<h1>Admin Panel</h1><p>Simulated admin page.</p>")
NOT_FOUND = page(
    "IIS 10.0 Detailed Error - 404.0 - Not Found",
    "<h1>HTTP Error 404.0 - Not Found</h1>"
    "<p>Module: IIS Web Core<br>Handler: StaticFile<br>"
    "Error Code: 0x80070002</p>",
)
RUNTIME_ERROR = page(
    "Server Error in '/' Application.",
    "<h1>Server Error in '/' Application.</h1><h2>Runtime Error</h2>"
    "<p>Microsoft .NET Framework Version:4.0.30319; "
    "ASP.NET Version:4.8.9237.0</p>",
)
FAKE_CONFIG = (
    b'<?xml version="1.0" encoding="utf-8"?>\n'
    b"<!-- Synthetic honeypot configuration. No secrets. -->\n"
    b"<configuration><system.web>"
    b'<machineKey validationKey="FAKE-HONEYPOT-DO-NOT-USE" '
    b'decryptionKey="FAKE-HONEYPOT-DO-NOT-USE" />'
    b"</system.web></configuration>\n"
)
SESSION = (
    ("Cache-Control", "private"),
    (
        "Set-Cookie",
        "ASP.NET_SessionId=abc123def456ghi789jkl012mno345pq; "
        "path=/; HttpOnly; SameSite=Lax",
    ),
)


def load_png():
    for path in (
        HERE / "iisstart.png",
        Path("/usr/share/iis-honeypot/iisstart.png"),
        Path("/usr/local/bin/iisstart.png"),
        Path("iisstart.png"),
    ):
        try:
            return path.read_bytes()
        except OSError:
            pass
    return bytes.fromhex(
        "89504e470d0a1a0a0000000d49484452000000010000000108060000001f15c489"
        "0000000b49444154789c636000020000050001a5f645400000000049454e44ae426082"
    )


PNG = load_png()


def ordinary_reply(path, target, bleed, equivalence):
    if bleed and "web~1" in target:
        size = len(FAKE_CONFIG)
        return Reply(
            FAKE_CONFIG,
            (("Content-Range", f"bytes 0-{size - 1}/{size}"),),
            content_type="text/xml",
            status=206,
        )
    if equivalence and "admin" in target:
        return Reply(ADMIN)
    if path in {"/admin", "/admin/", "/admin/default.aspx"}:
        return Reply(
            LOGIN,
            (("Location", "/login.aspx?ReturnUrl=%2fadmin"),),
            status=302,
        )
    if path == "/login.aspx":
        return Reply(LOGIN)
    if path == "/iisstart.css":
        return Reply(CSS, content_type="text/css")
    if path == "/iisstart.png":
        return Reply(PNG, content_type="image/png")
    if path in {"/", "/iisstart.htm", "/index.htm", "/index.html", "/default.htm"}:
        return Reply(HOME, content_type="text/html")
    if path in {"/default.aspx", "/index.aspx"}:
        return Reply(ASPX, SESSION)
    if path in {
        "/owa/auth/logon.aspx", "/owa/", "/ecp/", "/_layouts/15/error.aspx"
    }:
        return Reply(OWA, SESSION)
    if path.endswith((".aspx", ".ashx", ".asmx", ".axd")):
        if "compil" in path or "runtime" in path:
            return Reply(RUNTIME_ERROR, status=500)
    return Reply(NOT_FOUND, content_type="text/html", status=404)


class BadBody(Exception):
    def __init__(self, status, message):
        super().__init__(message)
        self.status = status


class Handler(BaseHTTPRequestHandler):
    server_version = "Microsoft-IIS/10.0"
    sys_version = ""

    def __init__(self, *args, event_log, reporter, **kwargs):
        self.events = event_log
        self.reporter = reporter
        super().__init__(*args, **kwargs)

    def setup(self):
        self.request.settimeout(READ_TIMEOUT)
        super().setup()

    def version_string(self):
        return self.server_version

    def log_message(self, fmt, *args):
        pass

    def read_body(self):
        if self.headers.get_all("Transfer-Encoding"):
            raise BadBody(501, "Transfer-Encoding is not supported")
        lengths = self.headers.get_all("Content-Length") or []
        if not lengths:
            return b""
        if len(lengths) != 1:
            raise BadBody(400, "Duplicate Content-Length")

        value = lengths[0].strip()
        if not re.fullmatch(r"[0-9]+", value):
            raise BadBody(400, "Invalid Content-Length")
        value = value.lstrip("0") or "0"
        if len(value) > len(str(MAX_BODY)) or int(value) > MAX_BODY:
            raise BadBody(413, "Request body too large")
        length = int(value)
        try:
            data = self.rfile.read(length) if length else b""
        except TimeoutError:
            raise BadBody(408, "Request body timed out") from None
        if len(data) != length:
            raise BadBody(400, "Incomplete request body")
        return data

    def handle_method(self):
        src = self.client_address[0]
        try:
            data = self.read_body()
        except BadBody as exc:
            self.events.write({
                "src": src,
                "method": self.command,
                "path": self.path,
                "response_status": exc.status,
                "error": str(exc),
            })
            self.close_connection = True
            self.send_error(exc.status, str(exc))
            return

        raw_path = self.path.partition("?")[0]
        target = unquote(self.path)
        req = Request.decoded(
            unquote(raw_path), target, self.headers.items(), data
        )
        hit = find_fixture(req)
        hits, bleed, equivalence, kind = indicators(target, self.headers, data)
        reply = (
            hit.reply
            if hit is not None
            else ordinary_reply(
                raw_path.casefold(), target.casefold(), bleed, equivalence
            )
        )

        raw_request = (
            self.requestline + "\r\n"
            + "".join(f"{k}: {v}\r\n" for k, v in self.headers.items())
            + "\r\n" + data.decode("utf-8", "replace")
        )
        self.events.write(
            {
                "src": src,
                "method": self.command,
                "path": self.path,
                "decoded_path": target,
                "headers": dict(self.headers),
                "body_len": len(data),
                "body_preview": data[:500].decode("utf-8", "replace"),
                "raw_request": raw_request,
                "suspicious": hits,
                "nemesiis_likely": kind == "nemesiis",
                "iis2bleed_likely": bleed,
                "cve_2026_105519_likely": equivalence,
                "exploit_type": kind,
                "response_status": reply.status,
                "response_fixture": hit.name if hit else None,
                "response_marker": dict(reply.headers).get("X-Marker"),
            },
            detection=bool(kind or hit),
        )
        self.reporter.submit(src, kind, target, self.headers.items(), data)

        self.send_response(reply.status)
        self.send_header("X-Powered-By", "ASP.NET")
        self.send_header("X-AspNet-Version", "4.0.30319")
        self.send_header("Content-Type", reply.content_type)
        self.send_header("Content-Length", str(len(reply.body)))
        for name, value in reply.headers:
            self.send_header(name, value)
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(reply.body)

    do_GET = handle_method
    do_HEAD = handle_method
    do_POST = handle_method
    do_PUT = handle_method
    do_DELETE = handle_method


class Server(ThreadingHTTPServer):
    daemon_threads = True
    allow_reuse_address = True


class Server6(Server):
    address_family = socket.AF_INET6


def main():
    cfg = load_settings()
    events = EventLog(cfg)
    reporter = Reporter(cfg, events)
    handler = partial(Handler, event_log=events, reporter=reporter)
    server_cls = Server6 if ":" in cfg["host"] else Server

    with server_cls((cfg["host"], cfg["port"]), handler) as server:
        events.write({
            "event": "listening",
            "host": cfg["host"],
            "port": server.server_port,
            "log_path": cfg["log"],
            "reporting_enabled": cfg["enabled"],
        })
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass


if __name__ == "__main__":
    main()
