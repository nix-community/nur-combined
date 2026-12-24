# nur-packages

**My personal [NUR](https://github.com/nix-community/NUR) repository**

[![Cachix Cache](https://img.shields.io/badge/cachix-honkai-blue.svg)](https://honkai.cachix.org)

## Package Categories

- **`qrzAi.*`** ([`pkgs/qrz-ai/`](./pkgs/qrz-ai/)): AI skills, MCP servers, and agent tooling (e.g. `qrzAi.ponytail-skills`, `qrzAi.vmware-mcp`, `qrzAi.burpsuite-mcp-proxy`, `qrzAi.ida-no-mcp`).
- **`qrzCustomized.*`** ([`pkgs/qrz-customized/`](./pkgs/qrz-customized/)): Personal customized versions of packages that already exist in `nixpkgs` (e.g. `qrzCustomized.musescore`, `qrzCustomized.paseo`). Kept under a dedicated namespace to avoid overlay collisions with upstream `nixpkgs`; no backward-compatibility guarantees.
- **Top-level packages** ([`pkgs/uncategorized/`](./pkgs/uncategorized/)): Standalone packages not in `nixpkgs`, exposed flat at the top level (e.g. `audiveris`, `lanxin`, `opentrace`, `quartz`, `qylock`, `sam-toki-mouse-cursors`, `star-rail-grub-theme-firefly-cn`, `tiny-dlna`, `winc`).

> [!NOTE]
> `lanxin` is unfree and still depends on `gtk2` (marked broken in `nixpkgs-unstable`). To evaluate/build it via NUR or a custom `nixpkgs`, enable `allowUnfree = true` and configure `problems.handlers."gtk+".broken = "ignore"` (or `"warn"`).

## Binary Cache

Selected packages (see [cachix.toml](./cachix.toml)) are built and pushed to [honkai.cachix.org](https://honkai.cachix.org).

Using `cachix` CLI:

```bash
cachix use honkai
```

Or in your NixOS / Nix configuration:

```nix
nix.settings = {
  extra-substituters = [ "https://honkai.cachix.org" ];
  extra-trusted-public-keys = [
    "honkai.cachix.org-1:pl519y6s+PfkAR9Iqwsy5o5e+wjE2AZZrG9qB0SMrm8="
  ];
};
```

## Packages

<!-- PACKAGES_TABLE_START -->

<details open>
<summary>Package set: (Uncategorized) (11 packages)</summary>

| State | Path | Name | Version | Description |
| ----- | ---- | ---- | ------- | ----------- |
| `Unfree` `x86_64-linux` | `audiveris` | [audiveris](https://audiveris.github.io/audiveris/) | 5.11.0 | Open-source optical music recognition application |
| `Unfree` | `ignis` | [ignis](https://github.com/Nystik-gh/ignis) | 0-unstable-2026-12-18 | Self-hosted browser-based Obsidian client without obsidian-headless |
| `Unfree` `x86_64-linux` | `lanxin` | [lanxin](https://www.lanxin.cn/) | 9.10.0.113166 | Lanxin Instant Messenger |
| `x86_64-linux` | `opentrace` | [opentrace](https://github.com/Archeb/opentrace) | 1.5.2 | Visualized network route tracing with NextTrace |
| `x86_64-linux` | `quartz` | [quartz](https://quartz.jzhao.xyz) | 5.6.0 | Fast, batteries-included static-site generator for Markdown and Obsidian notes |
|  | `qylock` | [qylock](https://github.com/Darkkal44/qylock) | 0-unstable-2026-12-03 | qylock SDDM and Quickshell lockscreen themes (sparse checkout) |
| `Unfree` | `sam-toki-mouse-cursors` | [sam-toki-mouse-cursors](https://github.com/SamToki/Sam-Toki-Mouse-Cursors) | 10.01 | Sam Toki's mouse cursor themes for XCursor and Hyprcursor |
|  | `star-rail-grub-theme-firefly-cn` | [star-rail-grub-theme-firefly-cn](https://github.com/voidlhf/StarRailGrubThemes) | 20261121-044459 | Honkai: Star Rail Firefly (CN) GRUB2 theme |
|  | `tiny-dlna` | [tiny-dlna](https://github.com/mitnk/tiny-dlna) | 0-unstable-2026-11-30 | Tiny DLNA sender and receiver |
|  | `winc` | [winc](https://github.com/DEEIX-AI/Winc) | 0.3.1030 | Desktop code and text editor built with Rust and its own rendering engine |
| `Unfree` | `wpsoffice-365` | [wpsoffice-365](https://365.wps.cn) | 12.1.2.30327 | WPS 365 Office Suite (Writer, Presentation, Spreadsheets, and PDF) |
</details>

<details open>
<summary>Package set: qrzAi (7 packages)</summary>

| State | Path | Name | Version | Description |
| ----- | ---- | ---- | ------- | ----------- |
| `Unfree` | `qrzAi.ast-grep-skills` | [ast-grep-skills](https://github.com/ast-grep/agent-skill) | 0-unstable-2026-12-10 | Agent skills for ast-grep |
|  | `qrzAi.burpsuite-mcp-proxy` | [burpsuite-mcp-proxy](https://github.com/PortSwigger/mcp-proxy) | 1.0.0-unstable-2026-11-03 | Burp MCP SSE-to-stdio proxy |
| `Unfree` | `qrzAi.ida-no-mcp` | [ida-no-mcp](https://github.com/P4nda0s/IDA-NO-MCP) | 0-unstable-2026-07-26 | IDA Pro export plugin and AI reverse-engineering instructions without MCP |
|  | `qrzAi.mattpocock-skills` | [mattpocock-skills](https://github.com/mattpocock/skills) | 1.3.2-unstable-2026-12-23 | Matt Pocock's agent skills collection |
|  | `qrzAi.ponytail-skills` | [ponytail-skills](https://github.com/DietrichGebert/ponytail) | 5.4.0-unstable-2026-12-14 | Ponytail lazy senior dev agent skills |
| `Unfree` | `qrzAi.reverse-skills` | [reverse-skills](https://github.com/P4nda0s/reverse-skills) | 0-unstable-2026-05-06 | Reverse engineering agent skills collection |
|  | `qrzAi.vmware-mcp` | [vmware-mcp](https://github.com/ZacharyZcR/vmware-mcp) | 0-unstable-2026-01-15 | MCP server for controlling VMware Workstation Pro |
</details>

<details open>
<summary>Package set: qrzCustomized (3 packages)</summary>

| State | Path | Name | Version | Description |
| ----- | ---- | ---- | ------- | ----------- |
| `aarch64-linux` | `qrzCustomized.fex` | [fex](https://fex-emu.com/) | 2612.1 | FEX x86/x86-64 emulator for ARM64 Linux with DroidDeck Android/39-bit/thunk patches |
|  | `qrzCustomized.musescore` | [musescore](https://musescore.org/) | 4.7.8 | Music notation and composition software |
| `x86_64-linux` | `qrzCustomized.paseo` | [paseo](https://paseo.sh) | 0.22.4 | Paseo CLI and daemon from the official npm release |
</details>

<!-- PACKAGES_TABLE_END -->
