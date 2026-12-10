import argparse
import difflib
import json
import re
import subprocess
import sys
from pathlib import Path

FOLDER = Path(__file__).resolve().parent
sys.path.insert(0, str(FOLDER.parents[1]))
from tools.maintain import Pipe

SOURCES = ["native/protocol/src/daemon_config.rs", "native/protocol/src/rpc.rs"]
FIELD_RE = re.compile(
    r'\s*field\(\s*("[^"\\]*")\s*,\s*DaemonConfigKind::'
    r"(Bool|Integer|Float|Enum|Text|ReadOnly)\s*"
    r'(\{[^}]*\}|\([^)]*\))?\s*,\s*("[^"\\]*")\s*,?\s*\)\s*,?'
)


def parse_fields(source: str) -> dict[str, dict[str, object]]:
    clean = re.sub(r"//[^\n]*", "", source)
    integers = {
        m.group(1): int(m.group(2).replace("_", ""))
        for m in re.finditer(r"pub const (\w+): [iu](?:8|16|32|64|128|size) = (-?[\d_]+);", clean)
    }
    enums = {
        m.group(1): json.loads(f"[{m.group(2)}]")
        for m in re.finditer(r"pub const (\w+): &\[&str\] = &\[([^\]]*)\];", clean)
    }

    def parse_bound(raw: str):
        value = raw.strip()
        if const := re.fullmatch(r"(\w+) as i64", value):
            if const.group(1) not in integers:
                raise ValueError("Unknown upstream integer constant: " + const.group(1))
            return integers[const.group(1)]
        return 9223372036854775807 if value == "i64::MAX" else json.loads(value.replace("_", ""))

    catalog = (
        Pipe(clean)
        | (lambda s: s.split("pub const DAEMON_CONFIG_FIELDS:", 1)[1])
        | (lambda s: s.split("= &[", 1)[1].split("];", 1)[0])
    ).value
    fields: dict[str, dict[str, object]] = {}
    while catalog.strip():
        match = FIELD_RE.match(catalog)
        if match is None:
            raise ValueError("Unrecognized upstream configuration syntax")
        raw_key, kind, constraints, raw_default = match.groups()
        key = json.loads(raw_key)
        if key in fields:
            raise ValueError("Duplicate upstream key: " + key)
        field: dict[str, object] = {"kind": kind, "default": json.loads(raw_default)}
        if kind in ("Integer", "Float"):
            field.update(
                (name.strip(), parse_bound(val))
                for part in constraints.strip("{} ").split(",")
                if part.strip()
                for name, val in [part.strip().split(":", 1)]
            )
        elif kind == "Enum":
            field["values"] = enums[constraints.strip("() ")]
        fields[key] = field
        catalog = catalog[match.end() :]
    if not fields:
        raise ValueError("Empty upstream configuration catalog")
    return fields


def generate(ref: str) -> dict[str, object]:
    sources = {
        path: subprocess.check_output(
            ["gh", "api", f"repos/zerx-lab/FluxDown/contents/{path}?ref={ref}", "-H", "Accept: application/vnd.github.raw+json"],
            text=True,
        )
        for path in SOURCES
    }
    protocol = re.search(r"pub const PROTOCOL_VERSION: u32 = (\d+);", sources[SOURCES[1]])
    if protocol is None:
        raise ValueError("Cannot determine upstream RPC protocol version")
    return {
        "version": ref.removeprefix("v"),
        "protocolVersion": int(protocol.group(1)),
        "fields": parse_fields(sources[SOURCES[0]]),
    }


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate or check the pinned FluxDown daemon configuration contract")
    parser.add_argument("--ref", help="Upstream tag or revision; defaults to the package version")
    parser.add_argument("--check", action="store_true", help="Fail on upstream contract drift without modifying files")
    args = parser.parse_args()
    match = re.search(r'version = "([^"]+)";', (FOLDER / "default.nix").read_text())
    if match is None:
        raise ValueError("Cannot determine package version")
    content = json.dumps(generate(args.ref or f"v{match.group(1)}"), indent=2, sort_keys=True) + "\n"
    target = FOLDER / "settings-schema.json"
    if not args.check:
        target.write_text(content)
        return 0
    previous = target.read_text()
    if previous != content:
        sys.stdout.writelines(difflib.unified_diff(previous.splitlines(True), content.splitlines(True), fromfile="recorded", tofile="upstream"))
        return 1
    print("Upstream daemon configuration contract matches")
    return 0


if __name__ == "__main__":
    sys.exit(main())
