# openfortigui NixOS Flake Configuration

[![NixOS](https://img.shields.io/badge/NixOS-5277C3?logo=nixos&logoColor=white)](https://nixos.org)
[![GitHub tag](https://img.shields.io/github/v/tag/theinvisible/openfortigui)](https://github.com/theinvisible/openfortigui/tags)

A NixOS package for **openfortigui** — a Qt-based GUI for `openfortivpn`, the
open-source FortiGate VPN client. This package builds from source with Qt6 and
CMake, since it is not available in nixpkgs.

**Platforms:** `linux`

---

## Installation

The package is published through [NUR](https://github.com/nix-community/NUR)
as `nur.repos.ahmet-cetinkaya.openfortigui`. With the NUR overlay enabled:

```nix
{ pkgs, lib, ... }: let
  openfortigui = pkgs.nur.repos.ahmet-cetinkaya.openfortigui;
  # openfortigui re-execs itself through /proc/self/exe, which resolves to the
  # wrapped binary, so sudo must match that path, not bin/openfortigui.
  wrapped = "${openfortigui}/bin/.openfortigui-wrapped";
  # One entry per VPN profile in ~/.openfortigui/vpnprofiles. Replace <user>,
  # <uid> and the profile names with your own.
  startCommands = map (profile:
    "${wrapped} --start-vpn --vpn-name ${profile} --main-config /home/<user>/.openfortigui/main.conf --api-socket /run/user/<uid>/openfortiGUI")
    [ "MyProfile" ];
in {
  environment.systemPackages = [ openfortigui ];

  # Allow only the exact commands the GUI runs, never a wildcard.
  security.sudo.extraRules = [{
    groups = [ "wheel" ];
    commands = map (command: { inherit command; options = [ "NOPASSWD" ]; }) startCommands;
  }];

  # The VPN process finds its profiles through $HOME, which sudo resets.
  security.sudo.extraConfig = ''
    Cmnd_Alias OPENFORTIGUI_START = ${lib.concatStringsSep ", " startCommands}
    Defaults!OPENFORTIGUI_START env_keep += "HOME"
  '';
}
```

Do not add the sudo option that lets the caller set environment variables:
it allows `LD_PRELOAD` and turns the rule into root for any wheel user.

---

## Usage

Launch the application:

```bash
openfortigui
```

Or find it in your application menu. Starting a VPN tunnel requires root, so the
config above grants passwordless `sudo` for the exact `--start-vpn` command of
each profile. A profile added later in the GUI needs its own entry and a
rebuild.

---

## Updating

An update script is provided to automatically fetch the latest release:

```bash
./update.sh
```

The script:
1. Reads the latest GitHub release of [theinvisible/openfortigui](https://github.com/theinvisible/openfortigui/releases)
2. Computes the SRI hash of the source tarball with `nix flake prefetch`
3. Writes the new version and hash to `sources.json`

The bundled `openfortivpn` submodule is replaced at build time by a separately
pinned source in `default.nix`; the update script does not touch that pin.

---

## Build Dependencies

The package builds from source and links against the following libraries:

| Library                | Purpose                          |
|------------------------|----------------------------------|
| `qt6.qtbase`           | Qt6 GUI toolkit                  |
| `qt6Packages.qtkeychain`| Secure credential storage       |
| `openssl`              | TLS/SSL support                  |
| `ppp`                  | Point-to-Point Protocol daemon   |

Build tooling: `cmake`, `pkg-config`, `qt6.qttools`, `qt6.wrapQtAppsHook`.

---

## Package Structure

```text
openfortigui/
├── default.nix       # Nix derivation (sources, build inputs, install phase)
├── sources.json      # Pinned version and source hash, written by update.sh
├── update.sh         # Script to fetch the latest release and update sources.json
└── README.md
```

---

## License

openfortigui is licensed under the **GNU General Public License v3.0**. See the
[openfortigui repository](https://github.com/theinvisible/openfortigui) for
details.
