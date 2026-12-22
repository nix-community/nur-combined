"""Ordered, low-interaction HTTP response fixtures.

Rules inspect request data and return synthetic replies. They never execute
request content, read host identity, or submit external reports.
"""

from __future__ import annotations

import base64
import re
from collections.abc import Callable, Iterable
from dataclasses import dataclass


FLAGS = re.IGNORECASE | re.ASCII
HTML = "text/html; charset=utf-8"
MACHINE = b"WEB-FRONT-02"
IDENTITY = b"web-front-02\\svc_web"
RCE_BODY = b"NEMESIIS-RCE:" + MACHINE
FAKE_CONFIG = (
    b"<configuration><system.web>"
    b"<machineKey validationKey=\"0123456789ABCDEF0123456789ABCDEF0123456789ABCDEF0123456789ABCDEF\" "
    b"decryptionKey=\"0123456789ABCDEF0123456789ABCDEF\" validation=\"SHA1\" decryption=\"AES\" />"
    b"</system.web></configuration>"
)


@dataclass(frozen=True)
class Request:
    path: str
    target: str
    headers: tuple[tuple[str, str], ...]
    text: str
    folded: str

    @classmethod
    def decoded(
        cls,
        path: str,
        target: str,
        headers: Iterable[tuple[str, str]],
        body: bytes,
    ) -> Request:
        header_text = "\n".join(f"{key}: {value}" for key, value in headers)
        text = target + "\n" + header_text + "\n" + body.decode("utf-8", errors="replace")
        return cls(
            path=path.casefold(),
            target=target,
            headers=tuple(headers),
            text=text,
            folded=text.casefold(),
        )

    def header_values(self, name: str) -> tuple[str, ...]:
        wanted = name.casefold()
        return tuple(
            value
            for key, value in self.headers
            if key.casefold() == wanted
        )


@dataclass(frozen=True)
class Reply:
    body: bytes = b""
    headers: tuple[tuple[str, str], ...] = ()
    content_type: str = HTML
    status: int = 200


Scope = Callable[[Request], bool]
Matcher = Callable[[Request], Reply | None]
Renderer = Callable[[str], Reply]


@dataclass(frozen=True)
class Rule:
    name: str
    scope: Scope
    match: Matcher


@dataclass(frozen=True)
class Hit:
    name: str
    reply: Reply


# Cookieless-session segment variants seen in the wild, e.g. /(S(A))/,
# /(F(A))/, /(A(A))/ in place of the usual /(X(A))/. req.path is casefolded.
SESSION_SEGMENT = re.compile(r"/\([a-z]\(a\)\)/")


def nemesiis_path(req: Request) -> bool:
    if "/(x(a))/" in req.path:
        return (
            "/winsxs/" in req.path
            or "/asp.netwebadminfiles/default.aspx/" in req.path
        )
    # Other single-letter session segments are only in scope with the full
    # WinSxS webadmin traversal context, so ordinary paths do not match.
    return (
        SESSION_SEGMENT.search(req.path) is not None
        and "/winsxs/" in req.path
        and "/default.aspx/" in req.path
    )


def chanjet_identity_scope(req: Request) -> bool:
    return (
        "/(x(a))/" in req.path
        and "shared sub new" in req.folded
        and "httpcontext.current.response" in req.folded
        and "environment.username" in req.folded
    )


def contains(indicator: str, reply: Reply) -> Matcher:
    """Match an indicator in the decoded target or body."""
    needle = indicator.casefold()

    def match(req: Request) -> Reply | None:
        return reply if needle in req.folded else None

    return match


def capture(pattern: re.Pattern[str], render: Renderer) -> Matcher:
    """Render a reply from a bounded capture in the decoded target."""

    def match(req: Request) -> Reply | None:
        found = pattern.search(req.target)
        return render(found.group(1)) if found else None

    return match


def assignment(header: str, value_pattern: str) -> re.Pattern[str]:
    """Build an assignment matcher from trusted rule definitions."""
    return re.compile(
        rf'["“]{re.escape(header)}["”]\s*\)\s*=\s*["“]'
        rf'{value_pattern}["”]',
        FLAGS,
    )


MARKER = assignment("x-marker", r"nemesiis-([0-9a-f]{8,64})")
MARKER_ASSIGNMENT = assignment("x-marker", r"([a-z0-9._-]{1,128})")
NXD = assignment("x-nxd", r"([0-9a-f]{8,64})")
WRITE_LITERAL = re.compile(
    r'\br\.write\(\s*["“]([a-z0-9._-]{1,128})["”]\s*\)',
    FLAGS,
)
TAG_HEADER = re.compile(r"x-[0-9a-f]{6}", FLAGS)
TAG_LITERAL = re.compile(r'["“](R[0-9a-f]{6})["”]', FLAGS)

# Compared as text only. Never pass a header to a shell.
X_CMD_OBSERVED = re.compile(
    r"cmd\.exe[ \t]+/c[ \t]+echo[ \t]+(HG[0-9a-f]{8})"
    r"[ \t]+&&[ \t]+whoami",
    FLAGS,
)


def marker_reply(token: str) -> Reply:
    return Reply(headers=(("X-Marker", f"nemesiis-{token}"),))


def assignment_reply(token: str) -> Reply:
    return Reply(headers=(("X-Marker", token),))


def nxd_reply(token: str) -> Reply:
    return Reply(b"Nx-zD:" + MACHINE, (("X-NxD", token),))


def literal_reply(token: str) -> Reply:
    return Reply(token.encode("ascii"))


def rotated_tag(req: Request) -> Reply | None:
    tags = [
        (name, value)
        for name, value in req.headers
        if TAG_HEADER.fullmatch(name)
    ]
    if len(tags) != 1:
        return None

    name, value = tags[0]
    # This value goes into both an HTTP header and an HTML response.
    # Reflect only a short token, not arbitrary text or markup.
    if not re.fullmatch(r"[A-Za-z0-9._-]{1,128}", value):
        return None

    markers = set(TAG_LITERAL.findall(req.text))
    if len(markers) != 1:
        return None

    marker = next(iter(markers))
    body = (marker + value).encode("ascii") + b":" + MACHINE
    return Reply(body, ((name, value),))


def x_cmd(req: Request) -> Reply | None:
    if "x-cmd" not in req.folded or "wscript.shell" not in req.folded:
        return None

    values = req.header_values("X-Cmd")
    if len(values) != 1:
        return None

    found = X_CMD_OBSERVED.fullmatch(values[0])
    if found is None:
        return None

    marker = found.group(1).encode("ascii")
    return Reply(marker + b"\r\n" + IDENTITY + b"\r\n")


def identity(req: Request) -> Reply | None:
    indicators = (
        "environment.machinename",
        "dns.gethostname",
        "windowsidentity.getcurrent",
        "environment.username",
        "environment.userdomainname",
    )
    if any(item in req.folded for item in indicators):
        return Reply(IDENTITY + b"\r\n")
    return None


def config_or_secrets(req: Request) -> Reply | None:
    indicators = (
        "machinekey",
        "web.config",
        "appsettings",
        "connectionstrings",
        "readalltext",
        "getenvironmentvariable",
        "aws_access_key_id",
        "azure_client_secret",
    )
    if any(item in req.folded for item in indicators):
        return Reply(FAKE_CONFIG, content_type="text/xml; charset=utf-8")
    return None


def loader(req: Request) -> Reply | None:
    indicators = (
        "powershell",
        "mshta",
        "assembly.load",
        "downloadstring",
        "downloaddata",
        "invoke-expression",
        "invoke-webrequest",
        "certutil",
        "bitsadmin",
        "x-atouxl",
    )
    if any(item in req.folded for item in indicators):
        return Reply(b"NEMESIIS-DL:OK:" + MACHINE + b"\r\n")
    return None


def webshell_write(req: Request) -> Reply | None:
    write_indicators = ("writealltext", "createfile", "filestream", "streamwriter")
    shell_indicators = (".aspx", ".ashx", ".asmx", "webshell", "shell.aspx")
    if any(item in req.folded for item in write_indicators) and any(
        item in req.folded for item in shell_indicators
    ):
        return Reply(b"NEMESIIS-RUN:OK:" + MACHINE + b"\r\n")
    return None


FAKE_FILES = {
    "web.config": FAKE_CONFIG.decode(),
    "appsettings.json": '{"ConnectionStrings":{"Default":"Server=SQL01;Database=App;User Id=svc_web;Password=FakePassword123!"}}',
    "machine.config": FAKE_CONFIG.decode(),
}
FAKE_COMMANDS = {
    "whoami": IDENTITY.decode(),
    "hostname": MACHINE.decode(),
    "ipconfig": "Windows IP Configuration\r\n   IPv4 Address. . . : 10.0.0.42",
    "dir": " Directory of C:\\inetpub\\wwwroot\r\nweb.config  Default.aspx  bin",
    "systeminfo": "Host Name: WEB-FRONT-02\r\nOS Name: Microsoft Windows Server 2022 Standard",
}


def _fake_api(expr: str) -> str | None:
    folded = expr.casefold()
    if "file.readalltext" in folded or "configurationmanager" in folded:
        for name, content in FAKE_FILES.items():
            if name in folded:
                return content
        return FAKE_CONFIG.decode()
    if "directory.getfiles" in folded or "directory.getdirectories" in folded:
        return "C:\\inetpub\\wwwroot\\web.config\r\nC:\\inetpub\\wwwroot\\Default.aspx\r\nC:\\inetpub\\wwwroot\\bin"
    if "environment.getenvironmentvariable" in folded:
        return "C:\\Windows"
    if "webclient" in folded or "downloadstring" in folded or "downloaddata" in folded:
        return "NEMESIIS-DL:OK:" + MACHINE.decode()
    return None


def _vb_value(expr: str, req: Request, variables: dict[str, str]) -> str | None:
    parts = re.split(r"\s*(?:&|\+)\s*", expr.strip().rstrip(";"))
    output: list[str] = []
    for part in parts:
        part = part.strip().strip("()")
        literal = re.fullmatch(r'["“]([A-Za-z0-9 ._:/\\-]{0,128})["”]', part)
        if literal:
            output.append(literal.group(1)); continue
        folded = part.casefold()
        api = _fake_api(part)
        if api is not None:
            output.append(api); continue
        if "environment.machinename" in folded or "dns.gethostname" in folded:
            output.append(MACHINE.decode())
        elif "environment.username" in folded or "windowsidentity.getcurrent" in folded:
            output.append(IDENTITY.decode())
        elif folded in variables:
            output.append(variables[folded])
        else:
            header = re.search(r'request\.headers\(\s*["“]([A-Za-z0-9-]{1,64})["”]\s*\)', part, FLAGS)
            if not header: return None
            values = req.header_values(header.group(1))
            if len(values) != 1 or not re.fullmatch(r"[A-Za-z0-9 ._:/\\-]{0,128}", values[0]): return None
            output.append(values[0])
    result = "".join(output)
    return result if len(result) <= 512 else None


def fake_vb(req: Request) -> Reply | None:
    if "shared sub new" not in req.folded: return None
    variables: dict[str, str] = {}; body: list[str] = []; headers: list[tuple[str, str]] = []
    for statement in re.split(r"[\r\n\u2028;:]+", req.text)[:200]:
        header = re.search(r'(?:response|r)\.headers\(\s*["“]([A-Za-z0-9-]{1,64})["”]\s*\)\s*=\s*(.+)$', statement, FLAGS)
        if header:
            value = _vb_value(header.group(2), req, variables)
            if value is not None and re.fullmatch(r"[A-Za-z0-9 ._:/\\-]{0,128}", value): headers.append((header.group(1), value))
            continue
        write = re.search(r'(?:response|r)\.write\(\s*(.+)\)\s*$', statement, FLAGS)
        if write:
            value = _vb_value(write.group(1), req, variables)
            if value is not None: body.append(value)
            continue
        command = re.search(r'(?:process\.start|wscript\.shell|createobject).*?(whoami|hostname|ipconfig|systeminfo|dir)\b', statement, FLAGS)
        if command:
            body.append(FAKE_COMMANDS[command.group(1).casefold()] + "\r\n"); continue
        assignment = re.search(r'\b(?:dim\s+)?([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.+)$', statement, FLAGS)
        if assignment:
            value = _vb_value(assignment.group(2), req, variables)
            if value is not None: variables[assignment.group(1).casefold()] = value
    if body or headers: return Reply("".join(body).encode("ascii", "ignore"), tuple(headers))
    return None


def structural_fallback(req: Request) -> Reply | None:
    indicators = ("shared sub new", "httpcontext.current.response", "#if p=0")
    if all(item in req.folded for item in indicators):
        return Reply(RCE_BODY)
    return None


# First complete match wins. To add a fixture, add a rule here.
# Give a different attack family its own path scope.
RULES: tuple[Rule, ...] = (
    Rule("x-cmd", nemesiis_path, x_cmd),
    Rule(
        "nemesiis-header",
        nemesiis_path,
        contains(
            "x-nemesiis",
            Reply(RCE_BODY, (("X-NemesIIS", "ac"),)),
        ),
    ),
    Rule("nxd", nemesiis_path, capture(NXD, nxd_reply)),
    Rule("rotated-tag", nemesiis_path, rotated_tag),
    Rule("marker", nemesiis_path, capture(MARKER, marker_reply)),
    Rule(
        "marker-assignment",
        nemesiis_path,
        capture(MARKER_ASSIGNMENT, assignment_reply),
    ),
    Rule("rce-body", nemesiis_path, contains("nemesiis-rce:", Reply(RCE_BODY))),
    Rule("write-literal", nemesiis_path, capture(WRITE_LITERAL, literal_reply)),
    Rule("identity", nemesiis_path, identity),
    Rule("chanjet-identity", chanjet_identity_scope, identity),
    Rule("config-secrets", nemesiis_path, config_or_secrets),
    Rule("loader", nemesiis_path, loader),
    Rule("webshell-write", nemesiis_path, webshell_write),
    Rule("fake-vb", nemesiis_path, fake_vb),
    Rule("structural-fallback", nemesiis_path, structural_fallback),
)


def find_fixture(
    req: Request,
    rules: Iterable[Rule] = RULES,
) -> Hit | None:
    for rule in rules:
        if rule.scope(req):
            reply = rule.match(req)
            if reply is not None:
                return Hit(rule.name, reply)
    return None
