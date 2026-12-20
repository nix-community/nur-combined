"""Build a PrusaSlicer local-archive "configuration source" from UVtools'
PrusaSlicer presets plus Elegoo's resin settings table.

usage: generate.py UVTOOLS_PRUSASLICER_DIR ELEGOO_CSV VERSION OUT_DIR
"""

import csv
import io
import json
import re
import sys
import zipfile
from pathlib import Path

VENDOR_ID = "UVtoolsSLA"
REPO_ID = "uvtools-sla"

DEFAULT_PRINT = "Universal 0.05 - Medium Supports"
GENERIC_MATERIAL = "Generic Resin @UVtools"

PRINTER_DROP = {
    "inherits",
    "printer_settings_id",
    "printer_vendor",
    "host_type",
    "print_host",
    "printhost_apikey",
    "printhost_cafile",
}
PRINT_DROP = {"inherits", "sla_print_settings_id"}

# spreadsheet "Machine Type" (whitespace-collapsed, mode suffix stripped) -> UVtools printer presets
MACHINES = {
    "Jupiter": ["Elegoo Jupiter"],
    "Jupiter 2": ["Elegoo Jupiter 2"],
    "Mars": ["Elegoo Mars"],
    "Mars 2 Pro/Mars 2": ["Elegoo Mars 2", "Elegoo Mars 2 Pro"],
    "Mars 3 / Mars 3 Pro": ["Elegoo Mars 3"],
    "Mars 4": ["Elegoo Mars 4"],
    "Mars 4 MAX": ["Elegoo Mars 4 Max"],
    "Mars 4 DLP": ["Elegoo Mars 4 DLP"],
    "Mars 4 Ultra": ["Elegoo Mars 4 Ultra"],
    "Mars 5": ["Elegoo Mars 5"],
    "Mars 5 Ultra": ["Elegoo Mars 5 Ultra"],
    "Saturn / Saturn S": ["Elegoo Saturn", "Elegoo Saturn S"],
    "Saturn 2": ["Elegoo Saturn 2"],
    "Saturn 3": ["Elegoo Saturn 3"],
    "Saturn 3 Ultra": ["Elegoo Saturn 3 Ultra"],
    "Saturn 4": ["Elegoo Saturn 4"],
    "Saturn 4 Ultra": ["Elegoo Saturn 4 Ultra 12K"],
    "Saturn 4 Ultra 16K": ["Elegoo Saturn 4 Ultra 16K"],
    "Saturn 8K": ["Elegoo Saturn 8K"],
}
# no UVtools printer profile
SKIPPED_MACHINES = {"Jupiter SE", "Mars Pro"}

COLOURS = {
    "Grey": "#808080",
    "Black": "#202020",
    "Yellow": "#E8C820",
    "Beige": "#D8C8A0",
    "Blue": "#3050C0",
    "Maroon": "#800020",
    "Translucent": "#E0E0E0",
    "Clear Red": "#C02020",
    "Clear Green": "#20A040",
    "Clear Blue": "#2060C0",
    "White": "#F4F4F4",
    "Orchid": "#DA70D6",
    "Slate Blue": "#6A5ACD",
    "Medium Slate Blue": "#7B68EE",
    "Smoky Black": "#303030",
    "Clear": "#F0F0F0",
    "Mint Green": "#98E0B0",
    "Ceramic Grey": "#A0A0A0",
    "Neon-Pumpkin": "#FF7518",
    "Neon-Lemon": "#E8F020",
    "Neon-Lime": "#A0F020",
    "Neon-Peach": "#FF9070",
    "Grey To Purple": "#9070A0",
    "Space Grey": "#606870",
    "Vanilla": "#F3E5AB",
    "White Smoke": "#F5F5F5",
    "Red Clay": "#B05030",
    "Orange": "#F08020",
}


def read_ini(path: Path) -> dict[str, str]:
    out = {}
    for line in path.read_text(encoding="utf-8-sig").splitlines():
        if not line.strip() or line.startswith("#"):
            continue
        k, _, v = line.partition("=")
        out[k.strip()] = v.strip()
    return out


def section(kind: str, name: str, kv: dict[str, str]) -> str:
    lines = [f"[{kind}:{name}]"]
    lines += [f"{k} = {v}" for k, v in kv.items()]
    return "\n".join(lines) + "\n"


def clean(s: str) -> str:
    return re.sub(r"\s+", " ", s.replace("\xa0", " ")).strip()


def fmt(x: float) -> str:
    return f"{x:.3f}".rstrip("0").rstrip(".")


def mid(s: str) -> float:
    parts = [float(p) for p in s.split("-")]
    return round(sum(parts) / len(parts), 2)


def stages(s: str) -> tuple[float, float] | None:
    s = s.strip()
    if s == "/":
        return None
    a, b = s.split("+")
    return float(a), float(b)


def quote_list(names: list[str]) -> str:
    return ";".join(f'"{n}"' for n in names)


def machine_key(raw: str) -> tuple[str, str]:
    """-> (MACHINES key, mode suffix for preset names)"""
    m = clean(raw)
    mode = ""
    mm = re.match(r"^(.*?)（(.*)）$", m)
    if mm:
        m, desc = mm.group(1).strip(), mm.group(2)
        mode = "" if "normal speed" in desc else " Fast"
    return m, mode


def material_notes(row: dict[str, str], note: str) -> str:
    lines = [
        "Elegoo recommended settings (from the official resin settings table)",
        f"Bottom exposure {row['bottom']}s, normal exposure {row['normal']}s",
    ]
    if note:
        lines += [clean(note)]
    custom = []
    lift, lspeed, rspeed = row["lift"], row["lspeed"], row["rspeed"]
    if lift and lspeed and rspeed:
        h1, h2 = lift
        s1, s2 = lspeed
        r1, r2 = rspeed
        for p in ("Bottom", ""):
            custom += [
                f"{p}LiftHeight_{fmt(h1)}",
                f"{p}LiftSpeed_{fmt(s1)}",
                f"{p}LiftHeight2_{fmt(h2)}",
                f"{p}LiftSpeed2_{fmt(s2 if h2 else s1)}",
                f"{p}RetractSpeed_{fmt(r1)}",
                # retract mirrors the lift: fast first, then slow over the first lift stage
                f"{p}RetractHeight2_{fmt(h1 if h2 else 0)}",
                f"{p}RetractSpeed2_{fmt(r2 if h2 else r1)}",
            ]
    custom += [
        f"BottomWaitTimeBeforeCure_{fmt(row['rest'])}",
        f"WaitTimeBeforeCure_{fmt(row['rest'])}",
    ]
    lines += ["", "START_CUSTOM_VALUES", *custom, "END_CUSTOM_VALUES"]
    return "\\n".join(lines)


def resin_type(resin: str) -> str:
    r = resin.lower()
    for key, t in [
        ("dental", "Dental"),
        ("water washable", "Water Washable"),
        ("plant", "Plant-based"),
        ("abs", "ABS-like"),
        ("tough", "Tough"),
        ("thermochromic", "Thermochromic"),
    ]:
        if key in r:
            return t
    return "Standard"


def load_elegoo(csv_path: Path, printers: dict[str, dict]):
    materials: dict[str, dict[str, str]] = {}
    defaults: dict[str, list[str]] = {}
    with csv_path.open(encoding="utf-8") as f:
        rd = csv.reader(f)
        next(rd)
        for r in rd:
            (
                raw_machine,
                resin,
                note,
                color,
                bottom,
                normal,
                lh,
                lift,
                lspeed,
                rspeed,
                rest,
            ) = r
            key, mode = machine_key(raw_machine)
            if key in SKIPPED_MACHINES:
                continue
            if key not in MACHINES:
                sys.exit(f"unknown machine in spreadsheet: {raw_machine!r}")
            stems = MACHINES[key]
            for s in stems:
                if s not in printers:
                    sys.exit(f"UVtools has no printer {s!r}")
            resin, color = clean(resin), clean(color)
            lh_f = float(lh)
            row = dict(
                bottom=bottom.strip(),
                normal=normal.strip(),
                lift=stages(lift),
                lspeed=stages(lspeed),
                rspeed=stages(rspeed),
                rest=float(rest),
            )
            alias = f"Elegoo {resin} {color}"
            group = clean(key.replace("/", " & "))
            name = f"{alias} @{group} {fmt(lh_f)}{mode}"
            kv = {
                "alias": alias,
                "compatible_printers_condition": " or ".join(
                    f'printer_model=="{s}"' for s in stems
                ),
                "compatible_prints_condition": f"layer_height == {fmt(lh_f)}",
                "exposure_time": fmt(mid(row["normal"])),
                "initial_exposure_time": fmt(mid(row["bottom"])),
                "initial_layer_height": fmt(lh_f),
                "material_colour": COLOURS.get(color, "#808080"),
                "material_notes": material_notes(row, note),
                "material_type": resin_type(resin),
                "material_vendor": "Elegoo",
            }
            if name in materials:
                if materials[name] != kv:
                    print(
                        f"warning: conflicting duplicate {name!r}, keeping first",
                        file=sys.stderr,
                    )
                continue
            materials[name] = kv
            if resin == "Standard Resin 1.0" and color == "Grey" and not mode:
                for s in stems:
                    defaults.setdefault(s, []).append(name)
    return materials, defaults


def main():
    ps_dir, csv_path, version, out = sys.argv[1:]
    ps_dir, csv_path, out = Path(ps_dir), Path(csv_path), Path(out)

    printers = {p.stem: read_ini(p) for p in sorted((ps_dir / "printer").glob("*.ini"))}
    prints = {p.stem: read_ini(p) for p in sorted((ps_dir / "sla_print").glob("*.ini"))}
    if DEFAULT_PRINT not in prints:
        sys.exit(f"missing {DEFAULT_PRINT!r}")
    materials, defaults = load_elegoo(csv_path, printers)

    parts = [
        "[vendor]\n"
        f"repo_id = {REPO_ID}\n"
        "name = UVtools\n"
        f"config_version = {version}\n"
    ]
    for stem in printers:
        family = stem.split(" ")[0]
        name = stem[len(family) + 1 :] if family != "UVtools" else stem
        mats = [*defaults.get(stem, []), GENERIC_MATERIAL]
        parts.append(
            section(
                "printer_model",
                stem,
                {
                    "name": name,
                    "variants": "default",
                    "technology": "SLA",
                    "family": family,
                    "default_materials": quote_list(mats),
                },
            )
        )

    for stem, kv in printers.items():
        kv = {k: v for k, v in kv.items() if k not in PRINTER_DROP and v != ""}
        kv["printer_model"] = stem
        kv["printer_variant"] = "default"
        kv["default_sla_print_profile"] = DEFAULT_PRINT
        kv["default_sla_material_profile"] = (
            [*defaults.get(stem, []), GENERIC_MATERIAL]
        )[0]
        parts.append(section("printer", stem, kv))

    for stem, kv in prints.items():
        kv = {k: v for k, v in kv.items() if k not in PRINT_DROP and v != ""}
        parts.append(section("sla_print", stem, kv))

    parts.append(
        section(
            "sla_material",
            GENERIC_MATERIAL,
            {
                "exposure_time": "2.5",
                "initial_exposure_time": "30",
                "initial_layer_height": "0.05",
                "material_type": "Standard",
                "material_vendor": "Generic",
                "material_notes": "Placeholder values, tune exposure for your resin and printer.",
            },
        )
    )
    for name, kv in materials.items():
        parts.append(section("sla_material", name, kv))

    out.mkdir(parents=True, exist_ok=True)
    (out / f"{VENDOR_ID}.ini").write_text("\n".join(parts), encoding="utf-8")
    idx = f"min_slic3r_version = 2.6.0\n{version}\n"
    (out / f"{VENDOR_ID}.idx").write_text(idx, encoding="utf-8")

    manifest = {
        "name": "UVtools SLA",
        "id": REPO_ID,
        "url": "",
        "description": "UVtools resin printer profiles with Elegoo resin settings",
        "visibility": "",
    }

    def zip_bytes(files: dict[str, bytes]) -> bytes:
        buf = io.BytesIO()
        with zipfile.ZipFile(buf, "w", zipfile.ZIP_DEFLATED) as z:
            for name, data in files.items():
                info = zipfile.ZipInfo(name, (1980, 1, 1, 0, 0, 0))
                info.compress_type = zipfile.ZIP_DEFLATED
                z.writestr(info, data)
        return buf.getvalue()

    (out / "uvtools-sla.zip").write_bytes(
        zip_bytes(
            {
                "manifest.json": json.dumps(manifest, indent=2).encode(),
                "vendor_indices.zip": zip_bytes({f"{VENDOR_ID}.idx": idx.encode()}),
                f"{VENDOR_ID}/{version}.ini": (out / f"{VENDOR_ID}.ini").read_bytes(),
            }
        )
    )

    print(
        f"{len(printers)} printers, {len(prints)} prints, {len(materials) + 1} materials"
    )


main()
