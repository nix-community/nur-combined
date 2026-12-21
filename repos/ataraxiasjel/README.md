

# AtaraxiaDev's NUR repo

**My personal [NUR](https://github.com/nix-community/NUR) repository**

![Build and populate cache](https://github.com/AtaraxiaSjel/nur/workflows/Build%20and%20populate%20cache/badge.svg)

[![Cachix Cache](https://img.shields.io/badge/cachix-ataraxiadev--foss-blue.svg)](https://ataraxiadev-foss.cachix.org)

## Modules

* [authentik](https://goauthentik.io/), open-source Identity Provider focused on flexibility and versatility. Available as [services.authentik](modules/nixos/authentik.nix).

* [endfield-daily](https://github.com/AtaraxiaSjel), daily check-in bot for Arknights: Endfield. Available as [services.endfield-daily](modules/nixos/endfield.nix).

* [FlClashX](https://github.com/flclashx/FlClashX), a multi-platform proxy client based on ClashMeta with a privileged TUN Helper. Available as [services.flclashx](modules/nixos/flclashx.nix).

* [flibrary-opds](https://github.com/heimdallr/books), headless OPDS/web server for FLibrary book collections. Available as [services.flibrary-opds](modules/nixos/flibrary-opds.nix).

* [homepage](https://gethomepage.dev/), a modern, fully static, fast, secure fully proxied, highly customizable application dashboard. Available as [services.homepage-dashboard](modules/nixos/homepage.nix).
Disables NixOS's homepage-dashboard service.

* [hoyolab-claim-bot](https://github.com/AtaraxiaSjel/hoyolab-claim-bot/), hoyolab daily claim bot for Hoyoverse games. Available as [services.hoyolab-claim-bot](modules/nixos/hoyolab.nix).

* [lanotifica](https://github.com/alessandrolattao/lanotifica), mirror Android notifications to your Linux desktop over the local network. Available as [services.lanotifica](modules/nixos/lanotifica.nix).

* [mcp-gateway](https://github.com/MikkoParkkola/mcp-gateway), Universal MCP Gateway - single-port multiplexing with Meta-MCP for ~95% context token savings. Available as [services.mcp-gateway](modules/nixos/mcp-gateway.nix).

* [memogram](https://github.com/usememos/telegram-integration), a Telegram bot that saves messages and images to Memos. Available as [services.memogram](modules/nixos/memogram.nix).

* [memos](https://usememos.com), a privacy-first, lightweight note-taking solution. Available as [services.memos](modules/nixos/memos.nix).

  This module requires Memos >= v26.10 from the NUR overlay and replaces the nixpkgs `services.memos` module. Disable the built-in module with:

  ```nix
  disabledModules = [ "services/misc/memos.nix" ];
  ```

* [prometheus-podman-exporter](https://github.com/containers/prometheus-podman-exporter), Prometheus exporter for podman environments. Available as [services.prometheus.exporters.podman](modules/nixos/prometheus-exporters/podman.nix).

* [rinetd](https://github.com/samhocevar/rinetd), TCP/UDP port redirector. Available as [services.rinetd](modules/nixos/rinetd.nix).

* [rustic](https://github.com/rustic-rs/rustic), rustic - fast, encrypted, and deduplicated backups powered by Rust. Available as [services.rustic](modules/nixos/rustic.nix).
Usage [example](https://github.com/AtaraxiaSjel/nixos-config/tree/master/machines/Home-Hypervisor/backups.nix)

* [suwayomi-server](https://github.com/Suwayomi/Suwayomi-Server), a free and open source manga reader server that runs extensions built for Tachiyomi. Available as [services.suwayomi-server](modules/nixos/suwayomi-server.nix).

* [syncyomi](https://github.com/syncyomi/syncyomi/), an open-source project crafted to provide a seamless synchronization experience for TachiyomiSY. Available as [services.syncyomi](modules/nixos/syncyomi.nix).

* [telemt](https://github.com/telemt/lelemt/), MTProxy for Telegram on Rust + Tokio. Available as [services.telemt](modules/nixos/telemt.nix).

* [whoogle-search](https://github.com/benbusby/whoogle-search/), a self-hosted, ad-free, privacy-respecting metasearch engine. Available as [services.whoogle-search](modules/nixos/whoogle.nix).

* [wopiserver](https://github.com/cs3org/wopiserver/), a vendor-neutral application gateway compatible with the WOPI specifications. Available as [services.wopiserver](modules/nixos/wopiserver.nix).

## Home-manager modules

* [mcp-gateway](https://github.com/MikkoParkkola/mcp-gateway), Universal MCP Gateway - single-port multiplexing with Meta-MCP for ~95% context token savings. Available as [services.mcp-gateway](modules/home-manager/mcp-gateway.nix).

## Overlays

* [default](overlays/default.nix), default overlays that includes all [packages](pkgs/) from this nur repo.

* [grub2-unstable-argon2](overlays/grub2-unstable/), upstream version of grub2 with argon2 patches from aur. Tested on my [home-hypervisor](https://github.com/AtaraxiaSjel/nixos-config/tree/master/machines/Home-Hypervisor) machine.

## Packages

WIP
