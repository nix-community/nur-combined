# NixOSs

[![nixos cfg](https://img.shields.io/badge/NixOS%20cfg-3A8FB7?style=for-the-badge&logo=nixos&logoColor=BBDDE5)](https://nixos.org/)
![works](https://img.shields.io/badge/works-on%20my%20machines-FEDFE1?style=for-the-badge)
[![lint status](https://img.shields.io/github/actions/workflow/status/oluceps/nixos-config/lint.yaml?branch=trival&style=for-the-badge&label=lint&color=00AA90)](https://github.com/oluceps/nixos-config/actions?query=branch%3Atrival)

One flake for a personal fleet of workstations and VPS nodes on a routed overlay mesh. Services authenticate by identity rather than address, and every route is declared.

## Highlights

- **Single source of truth** — [`registry.toml`](registry.toml) generates per-host networking, routing, disks, and secrets via `flake-parts`.
- **Identity over addresses** — [SPIRE](https://spiffe.io/) issues 1-hour mTLS certificates bound to systemd units; services allowlist callers explicitly instead of trusting DNS or mesh IPs.
- **Sandboxed workloads** — Apps run in private network namespaces with explicit socket mounts and filtered Internet egress ([gateway](lib/realm/caddy-internet.nix)).
- **Locked disks & secrets** — Ephemeral LUKS roots with Secure Boot ([Lanzaboote](https://github.com/nix-community/lanzaboote)), 2-of-3 quorum network unlock on `eihort` ([nbde](https://github.com/milieuim/nbde)), and encrypted repo secrets ([Vaultix](https://github.com/oluceps/vaultix)).

## Architecture

<table width="100%">
<tr>
<td width="50%" valign="top"><a href="layout/realm-overview.svg"><img src="layout/realm-overview.svg" alt="Realm request paths and service identity boundaries" width="100%"></a></td>
<td width="50%" valign="top"><a href="layout/config-compiler.svg"><img src="layout/config-compiler.svg" alt="Nix declarations, static catalogs, and generated system configuration" width="100%"></a></td>
</tr>
</table>

Request paths & identity boundaries (left) and config compilation (right). [More diagrams](layout/README.md).

## Built with

[flake-parts](https://github.com/hercules-ci/flake-parts) · [Vaultix](https://github.com/oluceps/vaultix) · [SPIRE](https://spiffe.io/) · [Ghostunnel](https://github.com/ghostunnel/ghostunnel) · [Caddy](https://caddyserver.com/) · [nbde](https://github.com/milieuim/nbde) · [Lanzaboote](https://github.com/nix-community/lanzaboote) · [Disko](https://github.com/nix-community/disko) · [preservation](https://github.com/WilliButz/preservation) · [nix-topology](https://oddlama.github.io/nix-topology/)

**Docs:** [Realm](docs/realm.md) · [HTTP attestation](docs/realm-http-attestation.md) · [Deployment](docs/realm-deployment.md) · [Observability](docs/realm-observability.md) · [Network unlock](docs/draft/unlock-gate.md) · [Hardening](docs/systemd-hardening.md) · [VM tests](tests/)

<details>
<summary>Generated network topology</summary>

![Network topology](https://raw.githubusercontent.com/oluceps/nixos-config/refs/heads/topo-graph/main.svg)

</details>
