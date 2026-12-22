# NixOS Configuration

A clean, modular, and flake-based NixOS configuration for my personal machines.

## 🚀 Features

- **Flake-based**: Reproducible system and home configuration.
- **Modular Structure**: Clean separation of core, desktop, and app modules.
- **Home Manager**: Declarative user-specific environment and dotfiles.
- **Plasma 6**: Modern desktop environment.
- **NVIDIA Support**: Configured for RTX 4080 Super with Wayland support.
- **Two hosts**: `karakiz` (desktop) and `akana` (home server running Dokploy and a Cloudflare tunnel); host-specific settings live under `hosts/<host>/`.

## 📂 Structure

```
.
├── flake.nix             # Project entry point
├── flake.lock            # Dependency versions
├── hosts/                # Host-specific configurations
│   ├── karakiz/          # Main desktop (Ryzen 7 7800X3D + RTX 4080 Super)
│   └── akana/            # Home server (Dokploy, Cloudflare tunnel)
├── modules/              # Reusable NixOS modules
│   ├── core/             # Boot, Network, Users, Locale, Printing, Sound, Plasma 6, NVIDIA
│   └── apps/             # Development tools, AI/ML, General apps, Utilities
├── home/                 # Home Manager configurations
│   └── ac/               # User 'ac' profile
├── pkgs/                 # Custom packages; nur.nix is the package list, also exported to NUR
└── docs/adr/             # Architecture decision records
```

## 🛠️ Usage

### Apply Configuration

From any working directory, apply the configuration to a host, run on that host:

```bash
ac-nix-apply karakiz
```

The underlying script can also be run directly from this repository:

```bash
./scripts/apply.sh karakiz
```

### Update Dependencies

To update custom packages, the mpv scripts pinned in `../mpv/scripts.lock`, and flake inputs. It reports every failed update and does not apply anything; run `ac-nix-apply <host>` afterwards:

```bash
ac-nix-update
```

### Cleanup

To collect unused Nix store paths and drop their boot entries:

```bash
ac-nix-cleanup
```

### Check Configuration

To verify the configuration without building or activating it:

```bash
nix flake check --no-build
```
