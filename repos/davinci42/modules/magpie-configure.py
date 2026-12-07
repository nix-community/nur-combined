# pyright: reportAny=false, reportExplicitAny=false, reportUnusedCallResult=false
import argparse
import json
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Any


class ConfigurationError(Exception):
    pass


def read_json(path: Path, default: Any = None) -> Any:
    raw = path.read_bytes().removeprefix(b"\xef\xbb\xbf").strip() if path.exists() else b""
    return ({} if default is None else default) if not raw else json.loads(raw.decode())


def write_json(path: Path, data: Any) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(prefix=f".{path.name}.", dir=str(path.parent))
    tmp = Path(tmp_name)
    try:
        os.fchmod(fd, 0o600)
        with os.fdopen(fd, "wb") as f:
            f.write((json.dumps(data, indent=2) + "\n").encode())
            f.flush()
            os.fsync(f.fileno())
        tmp.replace(path)
    except BaseException:
        tmp.unlink(missing_ok=True)
        raise


def merge_items(
    items: list[dict[str, Any]],
    key: str,
    declared: dict[str, dict[str, Any]],
    stale: set[str],
    replace: bool = False,
) -> list[dict[str, Any]]:
    out: list[dict[str, Any]] = []
    seen: set[str] = set()
    for item in items:
        ident = item.get(key)
        if ident in stale:
            continue
        if isinstance(ident, str) and ident in declared:
            out.append(declared[ident] if replace else item | declared[ident])
            seen.add(ident)
        else:
            out.append(item)
    return out + [declared[k] for k in sorted(declared.keys() - seen)]


def run_magpie(bin_path: str, args: list[str], env: dict[str, str] | None = None) -> str:
    res = subprocess.run([bin_path, *args], check=False, capture_output=True, text=True, env=env)
    if res.returncode != 0:
        raise ConfigurationError(f"magpie {' '.join(args)} failed: {(res.stderr or res.stdout).strip() or res.returncode}")
    return res.stdout


def load_settings(raw: dict[str, Any], secret_file: str | None) -> dict[str, Any]:
    declared = {k: v for k, v in raw.items() if v is not None}
    if secret_file:
        private = {k: v for k, v in read_json(Path(secret_file)).items() if v is not None}
        if declared.keys() & private.keys():
            raise ConfigurationError("settings and settingsFile must not contain duplicate keys")
        declared.update(private)
    return declared


def sync_settings(folder: Path, declared: dict[str, Any], prev: set[str]) -> None:
    if not declared and not prev:
        return
    path = folder / "settings.json"
    data = read_json(path)
    for key in prev - declared.keys():
        data.pop(key, None)
    write_json(path, data | declared)


def validate_settings(declared: dict[str, Any], magpie: str) -> None:
    with tempfile.TemporaryDirectory(prefix="magpie-schema-") as tmp:
        env = os.environ | {"HOME": tmp, "XDG_CONFIG_HOME": f"{tmp}/.config"}
        schema = {i["key"]: i for i in json.loads(run_magpie(magpie, ["settings", "list", "--json"], env))}
    types = {"on|off": bool, "text": str, "list": list}
    errors: list[str] = []
    for k, v in sorted(declared.items()):
        spec = schema.get(k)
        if not spec:
            errors.append(f"unknown setting {k!r}")
            continue
        kind = spec.get("type", "")
        if (kind in types and not isinstance(v, types[kind])) or (
            kind == "number" and (isinstance(v, bool) or not isinstance(v, (int, float)))
        ):
            errors.append(f"setting {k!r} expects {kind}")
        if spec.get("choices") and v not in spec["choices"] and not (kind == "number" and isinstance(v, (int, float)) and str(v) in spec["choices"]):
            errors.append(f"setting {k!r} value {v!r} not in {spec['choices']!r}")
    if errors:
        raise ConfigurationError("Invalid Magpie settings: " + "; ".join(errors))


def sync_home(folder: Path, manifest: dict[str, Any], secret_file: str | None, magpie_arg: str | None) -> None:
    ledger_path = folder / ".nix-hm-managed.json"
    prev = read_json(ledger_path)
    app = Path("/Applications/Magpie.app/Contents/MacOS/magpie")
    magpie = (magpie_arg if magpie_arg and Path(magpie_arg).is_file() else None) if magpie_arg else (
        shutil.which("magpie") or (str(app) if app.is_file() else None)
    )

    declared = load_settings(manifest.get("settings", {}), secret_file)
    if manifest.get("validateSettings", True) and declared and magpie:
        validate_settings(declared, magpie)
    sync_settings(folder, declared, set(prev.get("settings", [])))

    mcp = manifest.get("mcp", {})
    hub = mcp.get("hub")
    servers = {n: {k: v for k, v in c.items() if v is not None} | {"name": n} for n, c in mcp.get("servers", {}).items()}
    prev_servers, prev_hub = set(prev.get("mcpServers", [])), bool(prev.get("mcpHub", False))
    if hub is not None or prev_hub or servers or prev_servers:
        lib_data = read_json(folder / "library.json")
        if hub is not None:
            lib_data["mcpHub"] = hub
        elif prev_hub:
            lib_data.pop("mcpHub", None)
        lib_data["mcp"] = merge_items(lib_data.get("mcp") or [], "name", servers, prev_servers - servers.keys(), replace=True)
        write_json(folder / "library.json", lib_data)
        if mcp.get("sync", True) and magpie:
            run_magpie(magpie, ["library", "sync"])

    rtk = sorted(set(manifest.get("rtk", {}).get("agents", [])))
    prev_rtk = set(prev.get("rtkAgents", []))
    if (rtk or prev_rtk) and magpie:
        for agent in sorted(prev_rtk - set(rtk)):
            run_magpie(magpie, ["library", "rtk", "off", agent])
        for agent in rtk:
            run_magpie(magpie, ["library", "rtk", "on", agent])

    plugins = {s: {"spec": s, "options": o} for s, o in manifest.get("plugins", {}).items()}
    prev_plugins = set(prev.get("plugins", []))
    if plugins or prev_plugins:
        p_path = folder / "plugins.json"
        existing_list: list[dict[str, Any]] = read_json(p_path).get("plugins") or []
        existing = {e["spec"] for e in existing_list if isinstance(e.get("spec"), str)}
        stale_p = prev_plugins - plugins.keys()
        if magpie:
            for s in sorted(stale_p & existing):
                run_magpie(magpie, ["plugin", "rm", s])
            for s in sorted(plugins.keys() - existing):
                run_magpie(magpie, ["plugin", "add", s])
        p_data = read_json(p_path)
        p_data["plugins"] = merge_items(p_data.get("plugins") or [], "spec", plugins, stale_p)
        write_json(p_path, p_data)

    ledger = {
        "settings": sorted(declared),
        "mcpHub": hub is not None,
        "mcpServers": sorted(servers),
        "rtkAgents": rtk if magpie else sorted(prev_rtk),
        "plugins": sorted(plugins),
    }
    write_json(ledger_path, ledger) if any(ledger.values()) else ledger_path.unlink(missing_ok=True)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("settings", nargs="?")
    parser.add_argument("--home-manifest")
    parser.add_argument("--settings-file")
    parser.add_argument("--config-dir")
    parser.add_argument("--magpie-bin")
    args = parser.parse_args(argv)
    try:
        base = args.config_dir or (
            f"{os.environ['XDG_CONFIG_HOME'].strip()}/magpie"
            if os.environ.get("XDG_CONFIG_HOME", "").strip().startswith("/")
            else f"{os.environ.get('HOME', '').strip()}/.config/magpie"
        )
        if not base.startswith("/"):
            raise ConfigurationError("HOME or XDG_CONFIG_HOME must be an absolute path")
        folder = Path(base)
        if args.home_manifest:
            sync_home(folder, read_json(Path(args.home_manifest)), args.settings_file, args.magpie_bin)
        elif args.settings:
            ledger_path = folder / ".nix-managed-keys.json"
            declared = load_settings(read_json(Path(args.settings)), args.settings_file)
            sync_settings(folder, declared, set(read_json(ledger_path, [])))
            write_json(ledger_path, sorted(declared)) if declared else ledger_path.unlink(missing_ok=True)
        else:
            raise ConfigurationError("Either a settings file or --home-manifest must be provided")
    except ConfigurationError as error:
        print(error, file=sys.stderr)
        return 1
    except (OSError, ValueError, KeyError, TypeError):
        print("Failed to synchronize Magpie configuration; check permissions and JSON syntax", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
