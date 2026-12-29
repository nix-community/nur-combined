# so1ve/nur-packages

Ray's personal [NUR](https://github.com/nix-community/NUR) repository

[![CI](https://github.com/so1ve/nur-packages/actions/workflows/ci.yml/badge.svg)](https://github.com/so1ve/nur-packages/actions/workflows/ci.yml)
[![Binary cache](https://img.shields.io/badge/cache-cache.so1ve.dev-blue.svg)](https://cache.so1ve.dev/nix-cache-info)

## Packages

| Attribute | Documentation |
| --- | --- |
| `ab-download-manager` | [Usage](pkgs/ab-download-manager/README.md) |
| `age` | [Upstream](https://github.com/FiloSottile/age) |
| `alger-music-player` | [Upstream](https://github.com/algerkong/AlgerMusicPlayer) |
| `antigravity-app` | [Upstream](https://antigravity.google/product/antigravity) |
| `antigravity-cli` | [Upstream](https://antigravity.google/product/antigravity-cli) |
| `antigravity-ide` | [Upstream](https://antigravity.google/product/antigravity-ide) |
| `baidunetdisk` | [Upstream](https://pan.baidu.com/) |
| `baidupcs-go` | [Upstream](https://github.com/qjfoidnh/BaiduPCS-Go) |
| `bluesky-pds` | [Upstream](https://github.com/bluesky-social/pds) |
| `bluez-5_86` | [Upstream](https://github.com/bluez/bluez) |
| `caddy-naive` | [Usage](pkgs/caddy-naive/README.md) |
| `cargo-pretty` | [Upstream](https://github.com/romancitodev/cargo-pretty) |
| `cirrus-music` | [Upstream](https://github.com/Guang233/CirrusMusic) |
| `deepseek-harness` | [Usage](pkgs/deepseek-harness/README.md) |
| `dsh-plugins` | [Plugin catalog and updates](pkgs/dsh-plugins/README.md) |
| `dingtalk` | [Upstream](https://www.dingtalk.com/) |
| `firefoxpwa-xwayland` | [Usage](pkgs/firefoxpwa-xwayland/README.md) |
| `flutter-rust-bridge-codegen` | [Upstream](https://github.com/fzyzcjy/flutter_rust_bridge) |
| `gemini-desktop-linux` | [Usage](pkgs/gemini-desktop-linux/README.md) |
| `google-colab-cli` | [Upstream](https://github.com/googlecolab/google-colab-cli) |
| `gradle-language-server` | [Usage](pkgs/gradle-language-server/README.md) |
| `haimacloud` | [Upstream](https://pc.haimacloud.com/) |
| `herdr` | [Upstream](https://github.com/herdrdev/herdr) |
| `kelivo` | [Upstream](https://github.com/Chevey339/kelivo) |
| `kotlin-lsp` | [Usage](pkgs/kotlin-lsp/README.md) |
| `maaend` | [Upstream](https://github.com/MaaEnd/MaaEnd) |
| `magpie` | [Upstream](https://github.com/yetone/magpie) |
| `peazip-rar` | [Usage](pkgs/peazip-rar/README.md) |
| `pocket-id` | [Upstream](https://github.com/pocket-id/pocket-id) |
| `r-maple-mono-nf-cn` | [Usage](pkgs/r-maple-mono-nf-cn/README.md) |
| `rea` | [Usage](pkgs/rea/README.md) |
| `rime-frost` | [Upstream](https://github.com/gaboolic/rime-frost) |
| `rime-lmdg` | [Upstream](https://github.com/amzxyz/rime-wanxiang-data) |
| `rime-wanxiang` | [Upstream](https://github.com/amzxyz/rime-wanxiang) |
| `sunloginclient` | [Usage](pkgs/sunloginclient/README.md) |
| `tangled` | [Upstream](https://tangled.org/tangled.org/core) |
| `waywallen` | [Usage](pkgs/waywallen/README.md) |
| `xwayland-satellite` | [Upstream](https://github.com/Supreeeme/xwayland-satellite) |
| `yanhekt-autoslides` | [Upstream](https://github.com/BIT-Admin/Yanhekt-AutoSlides) |
| `winboat-unstable` | [Usage](pkgs/winboat-unstable/README.md) |
| `yesplaymusic` | [Usage](pkgs/yesplaymusic/README.md) |
| `yesplaymusic-plugins` | [Plugin catalog and updates](pkgs/yesplaymusic-plugins/README.md) |

## [NUR](https://github.com/nix-community/NUR)

### Package

```nix
environment.systemPackages = [
  pkgs.nur.repos.so1ve.ab-download-manager
];
```

### Home Manager module

```nix
imports = [
  inputs.nur.repos.so1ve.homeModules.ab-download-manager
];
```

## Flake

### Run or install

```bash
nix run github:so1ve/nur-packages#ab-download-manager
nix profile install github:so1ve/nur-packages#ab-download-manager
```

### Input

```nix
{
  inputs.so1ve.url = "github:so1ve/nur-packages";
}
```

### Overlay

```nix
{ inputs, pkgs, ... }:
{
  nixpkgs.overlays = [ inputs.so1ve.overlays.default ];
  environment.systemPackages = [ pkgs.so1ve.magpie ];
}
```

## Binary cache

Packages are served through [Firn](https://github.com/so1ve/firn) at
`https://cache.so1ve.dev`.

```nix
nix.settings = {
  extra-substituters = [ "https://cache.so1ve.dev" ];
  extra-trusted-public-keys = [
    "cache.so1ve.dev-1:SijyzF9iE/VZwMXgMpd/HrNX9iItDZ1tdiNdeGakQGY="
  ];
};
```

Allowed repositories can upload via GitHub Actions OIDC with no repository
secrets:

```yaml
permissions:
  contents: read
  id-token: write
  packages: write
steps:
  - uses: so1ve/firn@main
    with:
      server: https://cache.so1ve.dev
```

## Update package sources

```bash
nix run .#update
```
