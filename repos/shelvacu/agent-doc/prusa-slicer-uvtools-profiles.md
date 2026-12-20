# prusa-slicer-uvtools-profiles

PrusaSlicer "configuration source" (local archive) with UVtools' resin printer
presets (`PrusaSlicer/printer`, `PrusaSlicer/sla_print` in the UVtools source)
plus SLA materials generated from Elegoo's official resin settings table.

## Why a local archive

Since 2.6, PrusaSlicer only loads third-party vendor bundles from a
"configuration source" (repo). A bundle dropped into `resources/profiles` is
ignored unless its `.idx` is also in the user's cache dir and its `repo_id`
matches a selected repo. Local archives (zip with `manifest.json`,
`vendor_indices.zip`, `<Vendor>/<version>.ini`) are the supported route and are
re-extracted from `source_path` on every start, so pointing at
`/etc/PrusaSlicer/uvtools-sla.zip` follows system updates. PrusaSlicer only
replaces the installed bundle when `config_version` increases, hence the manual
`version` in `package.nix`.

One-time setup per user: Configuration Wizard → Configuration Sources → Add
local archive → `/etc/PrusaSlicer/uvtools-sla.zip`, then pick printers on the
"UVtools" page and resins on "SLA Materials".

## Elegoo table

Source: Google Drive xlsx "ELEGOO resin settings on Mars Series & Saturn Series
& Jupiter Series(official)" (file id `1_jnyMfNkm4sPJhKyN46ey5CO-ks4MRyR`,
version 20261015). Converted to `elegoo-resin-settings.csv` with openpyxl
(header row onward, blank rows dropped). `generate.py` exits on an unknown
machine name, so a refreshed table needs `MACHINES` updated.

Mapping choices:
- exposure ranges → midpoint; the range is kept in `material_notes`
- lift `a+b` / speeds `s1+s2` → `LiftHeight`/`LiftHeight2`; retract `r1+r2`
  → `RetractSpeed` (fast, first) and `RetractSpeed2` over `RetractHeight2 = a`
  (mirrors the lift). Same values for the bottom layers.
- "Rest Time After Retract" → `WaitTimeBeforeCure`
- `/` (tilt-release Ultras) → no lift keys, printer profile's values apply
- UVtools reads `START_CUSTOM_VALUES` keys from material notes before printer
  notes (`SL1File.LookupCustomValue`), so materials override the printer.
- Jupiter SE and Mars Pro have no UVtools printer profile and are skipped.

Verified: wizard lists the source/printers/materials (PrusaSlicer 2.9.4 under
Xvfb), and an `.sl1` sliced with a generated material shows the Elegoo values
in `UVtoolsCmd print-properties`.
