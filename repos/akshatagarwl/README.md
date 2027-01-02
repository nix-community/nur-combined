# nur-packages

[![Build and populate cache](https://github.com/akshatagarwl/nur-packages/actions/workflows/build.yml/badge.svg)](https://github.com/akshatagarwl/nur-packages/actions/workflows/build.yml)

My [NUR](https://github.com/nix-community/NUR) repository: developer tools that nixpkgs does not ship. Built on x86_64-linux and aarch64-darwin.

| Package | What it does |
| --- | --- |
| `agent-vault` | Credential proxy for AI agents: agents hold placeholders, the vault adds the secrets (built from source, telemetry off) |
| `ardia` | Chromium browser and matching CLI (Apple Silicon, signed upstream releases) |
| `backplane` | Agentic hardware workspace: agents edit KiCad and CAD files while you watch (macOS; from source, no telemetry, no self-update) |
| `baros` | Version control for experiments, models and data: records each run with its inputs, metrics and outputs |
| `benchstat` | Statistical summaries and A/B comparisons of Go benchmarks |
| `cargo-dylint` | Run Rust lints from dynamic libraries |
| `cargo-hawk` | Workspace-aware public API lints (upstream release binaries) |
| `cargo-unused-allow` | Find unused `#[allow(...)]` attributes |
| `cargo-workspace-unused-pub` | Find unused `pub` items in a Rust workspace |
| `pmat` | Code quality and AI context toolkit |
| `casita` | Cachix's content-addressed store for source code and build artifacts (pre-release) |
| `cua-driver` | Desktop automation CLI and MCP server (Apple Silicon, signed upstream release) |
| `ekacache` | Compile cache for C, C++, Rust and Go (`ec`), with its per-machine daemon (`ecd`) |
| `pi-env-daemon` | Pi Roam's daemon for Linux SSH hosts, static; point `PI_ROAM_PI_ENV_DAEMONS` at it to add them from a Mac (Linux only) |
| `pi-roam` | Pi Roam, Earendil's agentic workspace (local server, browser UI), built from source on Node 26.15.1+ |
| `pi-roam-tailnet` | Pi Roam plugin: tailnet machines and port forwards through its own Tailscale node (from source; log upload and Tailscale sign-in off by default) |
| `pi-session-sync` | Pi Roam plugin that keeps the sessions of two Pis the same, and its relay on workerd (`pi-session-sync-relay`) |
| `rexboard` | Attention board for coding agents running in Rex panes |
| `snaptune` | Real-time vocal pitch correction plugin (VST3, AU, LV2, standalone), built without usage pings |
| `telemetrygen` | Generate OpenTelemetry traces, metrics and logs |
| `warnalyzer` | Find unused code across a multi-crate Rust project |
| `workerd` | Cloudflare's Workers runtime (upstream release binaries) |

## Use

Through NUR:

```nix
nur.repos.akshatagarwl.cargo-dylint
```

As a flake:

```nix
inputs.akshatagarwl-nur.url = "github:akshatagarwl/nur-packages";
# then: akshatagarwl-nur.packages.${system}.pmat
# or the overlay: akshatagarwl-nur.overlays.default
```

`cargo-dylint` and `cargo-hawk` load lints into a rustup toolchain at run time, so they need rustup on `PATH`.
