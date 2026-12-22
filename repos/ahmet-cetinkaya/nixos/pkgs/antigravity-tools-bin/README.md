# Antigravity Tools NixOS Flake Configuration

[![NixOS](https://img.shields.io/badge/NixOS-5277C3?logo=nixos&logoColor=white)](https://nixos.org)
[![GitHub release](https://img.shields.io/github/v/release/lbjlaq/Antigravity-Manager)](https://github.com/lbjlaq/Antigravity-Manager/releases)

A NixOS package for **Antigravity Tools** — a professional game account manager and switcher. This package wraps the official Debian binary with automatic library path configuration.

**Platforms:** `x86_64-linux`

---

## Installation

The package is published through [NUR](https://github.com/nix-community/NUR)
as `nur.repos.ahmet-cetinkaya.antigravity-tools-bin`. With the NUR overlay enabled:

```nix
{ pkgs, ... }: {
  environment.systemPackages = [ pkgs.nur.repos.ahmet-cetinkaya.antigravity-tools-bin ];
}
```

---

## Usage

Launch the application:

```bash
antigravity_tools
```

Or find it in your application menu.

---

## Updating

An update script is provided to automatically fetch the latest release:

```bash
./update.sh
```

The script:
1. Reads the latest GitHub release of [lbjlaq/Antigravity-Manager](https://github.com/lbjlaq/Antigravity-Manager)
2. Prefetches the `.deb` package into the Nix store and takes its SRI hash
3. Writes the new version and hash to `sources.json`

Versions and checksums are validated before they are written, and a GitHub
rate limit is reported by name; set `GITHUB_TOKEN` to raise it.

---

## Runtime Dependencies

The package bundles and patches the following runtime libraries:

| Library           | Purpose                          |
|-------------------|----------------------------------|
| `gtk3`            | GTK3 GUI toolkit                 |
| `webkitgtk_4_1`   | WebKit GTK4 browser engine       |
| `libappindicator` | AppIndicator tray support        |
| `openssl`         | TLS/SSL support                  |
| `glib`            | Core GLib library                |
| `libgcc`          | GCC runtime library              |
| `libx11`          | X11 client library              |

---

## Package Structure

```text
antigravity-tools-bin/
├── default.nix       # Nix derivation (sources, build inputs, install phase)
├── sources.json      # Pinned version and hashes, written by update.sh
├── update.sh         # Script to fetch latest release and update hashes
└── README.md
```

---

## License

The binary is licensed under **CC-BY-NC-SA-4.0** (Creative Commons Attribution-NonCommercial-ShareAlike 4.0 International). See the [Antigravity-Manager repository](https://github.com/lbjlaq/Antigravity-Manager) for details.