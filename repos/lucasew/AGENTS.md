# AGENTS.md

## Mandates

- Do not unify `mise.toml` files.
- Prefer `sdw` over `sd` so you run the copy from this dotfiles tree, not a stale shim.
- Never run `modot codebase apply` on this repo.

## Where things live

- `nix/` - Nix/NixOS configs
- `nix/nodes/` - per-machine configs and non-NixOS bits (Android, etc.)
- `nix/pkgs/custom/` - custom package sources (`nix/overlay.nix`)
- `modules/` - modot modules (configs, base16 themes)
- `bin/` - CLI scripts (`source bin/source_me` for env); `bin/prelude` is only `sd` shim code — see `bin/prelude/README.md`
- `config/` - modot home templates (source of truth for shell snippets, not `bin/prelude`)

- `infra/` - Terraform
- `flake.nix` - global knobs (user, email, IPs, DE)
- `nix/nodes/common/sops.nix` - secrets via sops-nix

## Machines

- riverwood - laptop, Intel CPU/GPU, ext4, Sway/i3
- whiterun - desktop, Ryzen 5600G, ZFS, monitoring/containers
- ravenrock - Hostinger VPS, currently running Ubuntu, NixOS config in `nix/nodes/ravenrock`
- gpu-turbo - cloud GPU machine (`infra/turbo/gcp.tf`), NVIDIA legacy 470 config moved from old ravenrock
- grok-bot-vm-* - `#is_grokbot`

## Common commands

- NixOS apply: `sudo nixos-rebuild switch --flake .`
- Deploy: `sd nix rrun .#deploy`
- Build: `nix build .#nixosConfigurations.MACHINE.config.system.build.toplevel`
- Modot: `modot home apply` / `modot home plan` / `modot driver doctor`
