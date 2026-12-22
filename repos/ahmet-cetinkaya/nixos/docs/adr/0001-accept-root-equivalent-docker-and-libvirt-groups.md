---
status: accepted
date: 2026-12-19
---

# 0001. Keep `ac` in the root-equivalent docker and libvirtd groups

## Context

On karakiz, `ac` is in the `docker` group (since 03ce8ea8) and the `libvirtd` group (since 78fa69c6). Both allow passwordless root: `docker run -v /:/host` works, and so does a system VM that attaches the host disk. No commit records this as a decision; both groups were added for convenience. `virtualisation.libvirtd.qemu.runAsRoot = true` repeats the nixpkgs default. Coding agents on karakiz run without a sandbox (`modules/apps/ai/agents.nix`), so code running as `ac` is a realistic threat.

## Options

1. Keep both groups and document the risk. No workflow changes.
2. Keep docker, and set `runAsRoot = false` so system VMs run as `qemu-libvirtd`. Existing VM disks may need permission fixes.
3. Use rootless Docker and `runAsRoot = false`. Work `docker-compose` setups must be tested: ports below 1024 and networking change.

## Decision

Option 1, decided by the owner on 2026-12-20. Two findings ruled out the alternatives for now:

- Rootless Docker breaks the work stack. `insurup-dev-proxy` (Traefik) runs with `--network host` and serves `*.insurup.dev` on 127.0.0.1 ports 80 and 443; rootless "host" networking is the RootlessKit namespace, not the real host. About 34 GB of volumes under `/var/lib/docker` would also need moving.
- Removing the `docker` group and using `sudo docker` blocks coding agents, which run as `ac` without a TTY, from Testcontainers integration tests (InsurUp `core` and `insurgateway-platform`), `docker compose`, and `act`.

The `wheel` password does not protect against code that already runs as `ac`.

## Consequences

The sudo password and the narrowed openfortigui sudo rule are not a security boundary on karakiz. A separate plan will close the root path without blocking agents, for example a rootless Podman socket for Testcontainers and agents, with the rootful work stack started only through `sudo`. That plan supersedes this record.
