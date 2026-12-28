# nur-packages

**English** · [简体中文](README.zh-CN.md)

[![Cachix builds](https://github.com/JimmyWang0417/nur-packages/actions/workflows/cachix.yml/badge.svg?branch=main)](https://github.com/JimmyWang0417/nur-packages/actions/workflows/cachix.yml)

JimmyWang0417’s NUR repository provides coding agents, desktop applications, developer tools and themes for `x86_64-linux`. The [flake](flake.nix) pins `github:NixOS/nixpkgs/nixos-26.05`. Each package name below links to its recipe, including the current version and source hash.

[AI tools](#ai-coding-tools) · [HarmonyOS development tools](#harmonyos-development-tools) · [Other packages](#other-packages) · [Wallpapers](#wallpapers) · [Cachix](#cachix) · [Package interfaces in Chinese](docs/接口.md)

## Build and install

From a checkout with `nix-command` and `flakes` enabled, build the complete Paseo Bun suite and check both commands without installing it.

```bash
out=$(nix build --no-link --print-out-paths .#paseo-bun)
"$out/bin/paseo-bun" --version
"$out/bin/paseo-bun-desktop" --version
```

To install the local package in your user profile, run `nix profile add .#paseo-bun`. For a published package, replace `.#` with `github:JimmyWang0417/nur-packages#`. Local changes are only available from the checkout.

- **Flake** — Use `packages.x86_64-linux.paseo-bun`.
- **Overlay** — Add `overlays.default` to your overlays and use `pkgs.paseo-bun`, for example in `environment.systemPackages`.
- **NUR** — Use `pkgs.nur.repos.jimmywang0417.paseo-bun` or use `import ./default.nix { inherit pkgs; }` from this repository.

When you supply nixpkgs, allow unfree packages such as Typora and Qoder through `allowUnfree` or a suitable `allowUnfreePredicate`.

## AI coding tools

Installation does not register services, enable remote access or configure chat accounts. Starting an application may create its data directory or start a local process. See the [command and configuration reference](docs/接口.md#ai-编程工具) and [AUR coverage and reuse decisions](docs/AI补包TODO.md) in Chinese.

| Package | Upstream | Commands and requirements |
| --- | --- | --- |
| [`paseo-bun`](pkgs/paseo-bun/default.nix) | [Paseo Bun](https://github.com/maci0/paseo-bun) | `paseo-bun` provides the Bun AOT CLI and Elysia daemon. Run `paseo-bun-desktop` for the Tauri v2 desktop. |
| [`paseo-tray`](pkgs/paseo-tray/default.nix) | [Paseo Tray](https://github.com/ArcticLampyrid/paseo-tray) | `paseo-tray` is a Rust tray app for KDE. Provide `paseo` on PATH or set `cli_path` in `~/.config/paseo-tray/config.toml`. Automatic daemon start and stop default to off. |
| [`codexhub`](pkgs/codexhub/default.nix) | [CodexHub](https://github.com/happy-loki/codexhub) | `codexhub` bridges Codex and Feishu. Requires X11 or XWayland. Supply Codex and account credentials separately. Use `--help` to check the launcher. |
| [`hapi`](pkgs/hapi/default.nix) | [HAPI](https://github.com/tiann/hapi) | `hapi` includes `hapi hub` and `hapi runner`. Use `hapi --version` to inspect the package. In 0.37.3, `hapi hub --help` starts the Hub. Set `HAPI_HOME` to isolate data. |
| [`herdr-corral`](pkgs/herdr-corral/default.nix) | [Corral](https://github.com/xifan2333/herdr-corral) | `corral` and `corral-github` provide file, source control and GitHub panels. Plugin mode needs Herdr ≥0.7.0. Sign in to `gh` separately for GitHub. |
| [`thyra`](pkgs/thyra/default.nix) | [Thyra](https://github.com/Yubo-Cao/thyra) | `thyra --host 127.0.0.1 --open` serves the embedded PWA. Use a separate Herdr with protocol 22. The tested build is `0.9.1-thyra.4`. The package includes font and artwork notices. |
| [`hc-tui`](pkgs/hc-tui/default.nix) | [HC TUI](https://github.com/followcat/hc-tui) | `hc-tui` is a terminal frontend for Herdr Core. Provide `hc` on PATH. It may start the backend when no session exists. |
| [`dsh-gtk`](pkgs/dsh-gtk/default.nix) | [DSH GTK](https://github.com/abcabc0330/dsh-gtk) | Start `dsh web` from DeepSeek Harness, then run `dsh-gtk`. This GTK 3 and WebKitGTK 4.1 tray frontend defaults to `127.0.0.1:3080`. |
| [`deepseek-harness-eac`](pkgs/deepseek-harness-eac/default.nix) | [EAC Desktop](https://github.com/Ebony-Vinyl/EAC-Desktop) | `deepseek-harness-eac` runs the DSH workbench with Node.js 24, npm, ripgrep and libvips from nixpkgs. Only releases with a Linux amd64 deb qualify. |
| [`autohand-cli`](pkgs/autohand-cli/default.nix) | [Autohand](https://github.com/autohandai/code-cli) | `autohand` and `autohand --acp` use the standalone CLI without ahtraces. [Commercial terms](https://github.com/autohandai/code-cli/blob/v0.9.15/COMMERCIAL.md) restrict use and redistribution, so this package is marked unfree and excluded from Cachix. |
| [`stakpak`](pkgs/stakpak/default.nix) | [Stakpak](https://github.com/stakpak/agent) | `stakpak` and `stakpak acp` share one static binary for both AUR names (`stakpak-bin` and `agent-tui-bin`). Offline update checks can print a warning. |
| [`vtcode`](pkgs/vtcode/default.nix) | [VT Code](https://github.com/vinhnx/VTCode) | Run `vtcode` for the CLI or `VT_ACP_ENABLED=1 vtcode acp` for ACP. Includes the manual page. |
| [`token-monitor`](pkgs/token-monitor/default.nix) | [Token Monitor](https://github.com/Javis603/token-monitor) | `token-monitor` shows live token usage, costs and account limits. Run `token-monitor --version` to check the application version. |

### Using Paseo Bun alongside Paseo

This repository packages a [third-party Apache-2.0 fork](https://github.com/maci0/paseo-bun). It covers the [AUR source](https://aur.archlinux.org/packages/paseo-bun) and [binary](https://aur.archlinux.org/packages/paseo-bun-bin) channels with one Nix package. It uses the complete upstream Linux x64 desktop archive, keeps the `-bun.N` revision and installs the matching daemon beside the desktop executable. It leaves `paseo` and `paseo-server` available to standard Paseo.

Both variants use `~/.paseo` by default. To try the fork separately, export the same distinct `PASEO_HOME` for both commands before launch. Opening the desktop may start or reuse a daemon that stays running after the window closes. Avoid running two daemons against one data directory.

The fork lacks some Electron IPC, embedded Chromium automation and updater features. No same-machine comparison has established memory or token savings.

### Token Monitor

The Linux desktop app reads local session records for the tools you enable. You can use it on one machine without setting up a sync hub. The package extracts the app from the upstream AppImage and runs it with nixpkgs Electron. It keeps the [custom tokscale build](https://github.com/Javis603/token-monitor/blob/v0.109.0/scripts/vendor/tokscale.json) private to the app because it groups usage by workspace and session. The package leaves the `tokscale` command on your PATH untouched.

Check the pinned version from the checkout, then start the desktop app. The first command works without a graphical session. The repository checks for stable Linux releases daily.

```bash
nix eval --raw .#token-monitor.version
nix run .#token-monitor
```

## HarmonyOS development tools

For command-line development, get **Command Line Tools for Linux (x86)** (CLT) from the [Huawei Download Center](https://developer.huawei.com/consumer/cn/download/). Only Studio also needs IDE resources from the Mac x86 archive. The launchers set Node, Java and SDK paths for their child processes and leave shell startup files alone.

All entries are available through the flake and overlay. The public NUR set also contains `ohos-sdk` and `hokit`. Check the [pinned filenames and SHA-256 hashes](pkgs/deveco-studio/versions.json) and import the required ZIPs into the Nix store with their original names. With an existing `hdx` login you can download CLT and Studio using the command below. Import the registry and plugin ZIPs separately.

| Package or output | Huawei ZIP needed | Usage |
| --- | --- | --- |
| [`deveco-studio`](pkgs/deveco-studio/default.nix) | CLT + Studio (Mac x86) | `devecostudio` and a desktop entry. The Linux port shares the SDK and tools below. |
| [`deveco-command-line-tools`](pkgs/deveco-command-line-tools/default.nix) | CLT | Build and lint with `hvigorw`, `ohpm`, `hdc`, `hstack`, `codelinter` and `arkts-lsp`. |
| [`deveco-command-line-tools^extras`](pkgs/deveco-command-line-tools/default.nix) | CLT | Optional `api-compat`, `appanalyzer`, `codescanner` and `arktsdoc` commands. |
| [`deveco-cli`](pkgs/deveco-cli/default.nix) | CLT | Run `devecocli` to create and build projects. Tracks the stable npm release. |
| [`hdc`](pkgs/deveco-command-line-tools/hdc.nix) | CLT | Extract only the device connector and its libraries. Try `hdc list targets`. |
| [`deveco-sdk`](pkgs/deveco-command-line-tools/sdk.nix) | CLT | HarmonyOS SDK with OpenHarmony and HMS under `share/sdk/default`. |
| [`deveco-emulator`](pkgs/deveco-command-line-tools/emulator.nix) | CLT | Use `hemulator -license` to review terms. Device images are separate. |
| [`deveco-testing-hypium`](pkgs/deveco-testing-hypium/default.nix) | CLT | Run UI tests with `hypium-python`. Includes an isolated Python environment and `hdc`. |
| [`deveco-code-plugin`](pkgs/deveco-plugins/default.nix) | DevEco Code Plugin | Appears as CodeGenie in Studio. Includes the Linux x86_64 LanceDB binding. |
| [`deveco-ascf-plugin`](pkgs/deveco-plugins/default.nix) | ASCF Plugin | ASCF Support in Studio provides atomic service templates and converts mini programs. |
| [`ohpm-repo`](pkgs/ohpm-repo/default.nix) | ohpm-repo | Set up a private registry with `ohpm-repo install`. The service starts only on request. |
| [`hdx`](pkgs/hdx/default.nix) | — | Optional download helper. The packaged Windows client runs through Wine. |
| [`ohos-sdk`](pkgs/ohos-sdk/default.nix) | — | Public OpenHarmony SDK from NUR. Try `ohos-sdk clang --version` without a Huawei login. |
| [`hokit`](pkgs/hokit/default.nix) | — | Launch `hokit` from NUR. It prefers `hdc` on PATH and requires unfree packages. |

Both plugins are optional. The Linux port omits the Mac bundle’s copy of CodeGenie. Selecting ASCF uses a separate plugin directory so Studio can update its templates. See the [plugin installation guide](docs/接口.md#安装-studio-插件).

```bash
nix run .#fetch-deveco -- --component cli
nix run .#hdc -- -v
nix shell .#deveco-command-line-tools -c hvigorw --version
nix run .#deveco-cli -- create --app-name Hello
```

For manual imports use `nix store add --mode flat /path/to/file.zip`. To install the core tools and extensions together, run `nix profile add '.#deveco-command-line-tools^out,extras'`. This already includes `hdc`. See the [DevEco reference in Chinese](docs/接口.md#deveco-studio) for build and test examples.

## Other packages

The examples use the [overlay](overlay.nix). The [package interfaces](docs/接口.md#2-公共软件包) show how to set launch flags with `override` for Qoder and Trae CN and reference WhiteSur resources directly.

| Package | Upstream | Packaging and usage |
| --- | --- | --- |
| [`pkgs.crm`](pkgs/crm/default.nix) | [crm](https://github.com/wtklbm/crm) | Uses `buildRustPackage` with a checked-in `Cargo.lock`. The [AUR recipe](https://aur.archlinux.org/packages/crm) runs `cargo update -w` during builds. |
| [`pkgs.docker-easyconnect`](pkgs/docker-easyconnect/default.nix) | [hagb/docker-easyconnect](https://github.com/docker-easyconnect/docker-easyconnect) | `dockerTools.pullImage` pins the linux/amd64 GUI image by digest. No host deb is installed. Upstream maps localhost ports `5901`, `1080` and `8888`. OCI tags are updated manually. |
| [`pkgs.animeko`](pkgs/animeko/default.nix) | [Animeko](https://github.com/open-ani/animeko) | Pins the official AppImage with `fetchurl`, wraps `animeko` with `wrapType2` and uses its icon with `makeDesktopItem`. The `animeko-appimage` PKGBUILD is unnecessary. |
| [`pkgs.botmux`](pkgs/botmux/default.nix) | [Botmux](https://github.com/deepcoldy/botmux) | Uses `fetchurl` for the official ELF and adds `tmux` to PATH. |
| [`pkgs.claude-cage`](pkgs/claude-cage/default.nix) | [Claude Cage](https://github.com/Lee-xeo/Claude-Cage) | Unpacks the official amd64 deb and adds QEMU, OpenSSH and Git to PATH. Tracks weekly GitHub releases independently of `claude-cage-bin`. |
| [`pkgs.cc-switch`](pkgs/cc-switch/default.nix) | [CC Switch](https://github.com/farion1231/cc-switch) | Builds from source. Configure the Linux tray quick panel in the app or set `enableLinuxQuickPanelByDefault`. |
| [`pkgs.qoder-cn`](pkgs/qoder-cn/default.nix) | [Qoder CN](https://qoder.com.cn) | Shared recipe for the China deb `Qoder-CN-linux-amd64.deb`. Supports `extraFlags` and requires unfree packages. |
| [`pkgs.qoder`](pkgs/qoder/default.nix) | [Qoder](https://qoder.com) | Shared recipe for the international deb `Qoder-linux-amd64.deb`. Supports `extraFlags` and requires unfree packages. |
| [`pkgs.trae-cn`](pkgs/trae-cn/default.nix) | [Trae CN](https://www.trae.com.cn/) | Unfree `TRAE_CN-linux-x64.deb` with `extraFlags`. Daily checks use the CDN build number. The international edition is available as `nur.repos.lonerOrz.trae`. |
| [`pkgs.xjtutoolbox`](pkgs/xjtutoolbox/default.nix) | [XJTUToolBox](https://github.com/yan-xiaoo/XJTUToolBox) | Uses the upstream AppImage directly, skipping the AUR pacman archive. |
| [`pkgs.xjtu-course-genius`](pkgs/xjtu-course-genius/default.nix) | [XJTU Course Genius](https://github.com/Hz162/XJTU-Course-Genius) | Fetches the deb from GitHub releases independently of the AUR repository. |
| [`pkgs.xjtu-dzhz`](pkgs/xjtu-dzhz/default.nix) | [Dai Zong He Zi](https://github.com/xjtu-dzhz/dzhz) | Keeps the amd64 deb launcher and menu entry and uses Java and libraries from nixpkgs. |
| [`pkgs.grub-theme-dedsec`](pkgs/grub-theme-dedsec/default.nix) | [DedSec](https://github.com/VandalByte/dedsec-grub2-theme) | Also available through `nixosModules.grub-theme-dedsec`. Defaults to the `fuckery` background, 1440p and color icons. All three are configurable. |
| [`pkgs.tela-icon-theme`](pkgs/tela-icon-theme/default.nix) | [Tela](https://github.com/vinceliuice/Tela-icon-theme) | Installs the standard-color `Tela` directory only, without recoloring or the dark and light variants. |
| [`pkgs.typora`](pkgs/typora/default.nix) | [Typora with plugins](https://aur.archlinux.org/packages/typora-free-with-plugin) | Pins the free beta and [plugin sources](pkgs/typora/sources.nix), keeps settings in the user’s home and supports source, plugin and launch overrides. Requires unfree packages. [Tests and usage](docs/typora.md). |

```bash
nix --extra-experimental-features 'nix-command flakes' build --no-link .#animeko
nix --extra-experimental-features 'nix-command flakes' build --no-link .#typora
```

## Wallpapers

| Package | Upstream | Contents |
| --- | --- | --- |
| [`pkgs.breath-wallpapers`](pkgs/breath-wallpapers/default.nix) | [Breath](https://github.com/manjaro-contrib/artwork-themes-breath) | Installs Bamboo, Bamboo at Night, North and Foreland under `share/wallpapers`. [Manjaro mirror](https://code.manjaro.org/artwork/breath) |
| [`pkgs.endeavouros-wallpapers`](pkgs/endeavouros-wallpapers/default.nix) | [EndeavourOS Branding](https://github.com/endeavouros-team/Branding) | Installs the official default and light wallpapers under `share/wallpapers`. |
| [`pkgs.endeavouros-community-wallpapers`](pkgs/endeavouros-community-wallpapers/default.nix) | [Community wallpapers](https://github.com/EndeavourOS-Community-Editions/Community-wallpapers) | Installs both the classic and community collections under `share/wallpapers`. |
| [`pkgs.whitesur-kde`](pkgs/whitesur-kde/default.nix) | [WhiteSur KDE](https://github.com/vinceliuice/WhiteSur-kde) | Installs light and dark `3840x2160.jpg` files from `wallpaper/WhiteSur` and the `WhiteSur` decoration from `aurorae/main/WhiteSur/`. |

## Cachix

The [public cache](https://app.cachix.org/cache/jimmywang0417) serves redistributable `x86_64-linux` builds. With the [Cachix CLI](https://docs.cachix.org/using-a-cache) installed, enable the cache for all eligible packages.

```bash
cachix use jimmywang0417
```

Nix reuses an output when its store path matches. The flake uses this repository’s locked nixpkgs. Different nixpkgs revisions or package arguments in a NUR consumer can change the resulting path.

On a cache miss, Nix checks its other substituters and can build the package locally. Use [`--fallback`](https://nix.dev/manual/nix/latest/command-ref/conf-file.html#conf-fallback) if a cache advertises a path but the download fails. The build still needs its sources and dependencies.

```bash
nix build --fallback --no-link .#paseo-tray
```

<details>
<summary>Declarative NixOS configuration</summary>

Add these settings to your NixOS configuration and rebuild.

```nix
{
  nix.settings = {
    extra-substituters = [ "https://jimmywang0417.cachix.org" ];
    extra-trusted-public-keys = [
      "jimmywang0417.cachix.org-1:xLqnaqyVcB5wWWKJnBgEoTFa+FiCBnj1LXnIvXzhPLY="
    ];
  };
}
```

</details>

The [Cachix workflow](.github/workflows/cachix.yml) publishes eligible builds after pushes to `main` or a manual run. When the updater finishes successfully, Cachix builds run only if `main` has advanced since the update started. The repository variable `CACHIX_CACHE_NAME` selects `jimmywang0417`. The upload token is stored in the repository secret `CACHIX_AUTH_TOKEN`.

## Updates

The [update workflow](.github/workflows/update.yml) checks every rule in [updates.nix](updates.nix) weekly. Daily checks cover Token Monitor, Git revisions, HTTP versions and GitHub version fields. This covers themes and wallpapers here, so consumers only need to reference the outputs.

CI processes each package separately. If an update or build fails, CI keeps the previous version, lists the failure in the Actions summary and continues with the next package. It pushes the accepted changes in one commit. If any package fails and there are no changes to push, the run fails. A clean check with no updates succeeds.

Before committing changes, CI builds `ohos-sdk` and packages with `tagPrefix` or `cargoLock` when their inputs change. DevEco CLI and Hypium updates run tests that need no Huawei login. [Licensed ZIP updates](docs/接口.md#deveco-studio) require local archives and Huawei's SHA-256 checksums. Weekly Typora plugin changes also run layout, runtime and GUI tests.

[Patch maintenance](docs/补丁维护.md) covers daily read-only AUR, GitHub and Nixpkgs comparisons, isolated repair builds for Paseo Tray, DSH GTK and CC Switch, and public DevEco layout checks. Ambiguous repairs keep the previous package. Only the final publishing job can write to the repository.
