# nur-packages

[English](README.md) · **简体中文**

[![Cachix 发布状态](https://github.com/JimmyWang0417/nur-packages/actions/workflows/cachix.yml/badge.svg?branch=main)](https://github.com/JimmyWang0417/nur-packages/actions/workflows/cachix.yml)

JimmyWang0417 的 NUR 仓库提供 `x86_64-linux` 上的编程助手、桌面应用、开发工具和主题。[Flake](flake.nix) 锁定 `github:NixOS/nixpkgs/nixos-26.05`。点击下文的包名可查看配方、当前版本和来源哈希。

[AI 编程工具](#ai-编程工具) · [HarmonyOS 开发工具](#harmonyos-开发工具) · [其他软件包](#其他软件包) · [壁纸](#壁纸) · [Cachix](#cachix) · [完整接口文档](docs/接口.md)

## 构建与安装

启用 `nix-command` 和 `flakes` 后，在仓库根目录执行以下命令即可构建完整的 Paseo Bun 套件并检查两个命令的版本。构建不会安装软件。

```bash
out=$(nix build --no-link --print-out-paths .#paseo-bun)
"$out/bin/paseo-bun" --version
"$out/bin/paseo-bun-desktop" --version
```

要把本地包安装到个人 profile，可运行 `nix profile add .#paseo-bun`。引用已发布的包时，把 `.#` 换成 `github:JimmyWang0417/nur-packages#`。未发布的改动请在本地仓库构建。

- **Flake** — 使用 `packages.x86_64-linux.paseo-bun`。
- **Overlay** — 把 `overlays.default` 加入覆盖层，即可在 `environment.systemPackages` 等位置引用 `pkgs.paseo-bun`。
- **NUR** — 使用 `pkgs.nur.repos.jimmywang0417.paseo-bun`，或在仓库根目录使用 `import ./default.nix { inherit pkgs; }`。

使用自己的 nixpkgs 时，Typora、Qoder 等非自由包需要通过 `allowUnfree` 或 `allowUnfreePredicate` 放行。

## AI 编程工具

安装时不会注册服务、开启远程访问或配置聊天账号。主动运行应用后，应用可能创建数据目录或启动本地进程。详见[命令与配置](docs/接口.md#ai-编程工具)和 [AUR 对照、复用与取舍记录](docs/AI补包TODO.md)。

| 软件包 | 上游 | 命令与依赖 |
| --- | --- | --- |
| [`paseo-bun`](pkgs/paseo-bun/default.nix) | [Paseo Bun](https://github.com/maci0/paseo-bun) | `paseo-bun` 提供 Bun AOT 命令行和 Elysia 后台，`paseo-bun-desktop` 启动 Tauri v2 桌面。 |
| [`paseo-tray`](pkgs/paseo-tray/default.nix) | [Paseo Tray](https://github.com/ArcticLampyrid/paseo-tray) | `paseo-tray` 是 Rust 编写的 KDE 托盘。请在 PATH 提供 `paseo`，或在 `~/.config/paseo-tray/config.toml` 设置 `cli_path`。默认关闭后台自动启停。 |
| [`codexhub`](pkgs/codexhub/default.nix) | [CodexHub](https://github.com/happy-loki/codexhub) | `codexhub` 连接 Codex 和飞书，需 X11 或 XWayland。请自行准备 Codex 和账号凭据，可用 `--help` 检查入口。 |
| [`hapi`](pkgs/hapi/default.nix) | [HAPI](https://github.com/tiann/hapi) | `hapi` 同时提供 `hapi hub` 和 `hapi runner`。查版本用 `hapi --version`，0.37.3 的 `hapi hub --help` 会启动 Hub。用 `HAPI_HOME` 隔离数据。 |
| [`herdr-corral`](pkgs/herdr-corral/default.nix) | [Corral](https://github.com/xifan2333/herdr-corral) | `corral` 和 `corral-github` 提供文件、版本控制和 GitHub 面板。插件模式需要 Herdr ≥0.7.0，GitHub 功能需自行登录 `gh`。 |
| [`thyra`](pkgs/thyra/default.nix) | [Thyra](https://github.com/Yubo-Cao/thyra) | `thyra --host 127.0.0.1 --open` 启动内嵌 PWA。需另备支持协议 22 的 Herdr，实测版本为 `0.9.1-thyra.4`。包内附字体与图标许可声明。 |
| [`hc-tui`](pkgs/hc-tui/default.nix) | [HC TUI](https://github.com/followcat/hc-tui) | `hc-tui` 是 Herdr Core 终端前端。请通过 PATH 提供 `hc`，没有会话时前端可能启动后端。 |
| [`dsh-gtk`](pkgs/dsh-gtk/default.nix) | [DSH GTK](https://github.com/abcabc0330/dsh-gtk) | 先运行 DeepSeek Harness 提供的 `dsh web`，再运行 `dsh-gtk`。GTK 3 和 WebKitGTK 4.1 托盘前端默认连接 `127.0.0.1:3080`。 |
| [`deepseek-harness-eac`](pkgs/deepseek-harness-eac/default.nix) | [EAC Desktop](https://github.com/Ebony-Vinyl/EAC-Desktop) | `deepseek-harness-eac` 使用 nixpkgs 的 Node.js 24、npm、ripgrep 和 libvips 运行 DSH 工作台。只跟踪发布 Linux amd64 deb 的版本。 |
| [`autohand-cli`](pkgs/autohand-cli/default.nix) | [Autohand](https://github.com/autohandai/code-cli) | `autohand` 和 `autohand --acp` 使用独立 CLI，不安装 ahtraces。[商业条款](https://github.com/autohandai/code-cli/blob/v0.9.15/COMMERCIAL.md) 限制使用与再分发，按非自由包处理，不进入公共缓存。 |
| [`stakpak`](pkgs/stakpak/default.nix) | [Stakpak](https://github.com/stakpak/agent) | `stakpak` 和 `stakpak acp` 共用一个静态程序，合并 AUR 的 `stakpak-bin` 和 `agent-tui-bin`。断网时可能提示更新检查失败。 |
| [`vtcode`](pkgs/vtcode/default.nix) | [VT Code](https://github.com/vinhnx/VTCode) | `vtcode` 启动命令行，`VT_ACP_ENABLED=1 vtcode acp` 启用 ACP。包内附 man 手册。 |
| [`token-monitor`](pkgs/token-monitor/default.nix) | [Token Monitor](https://github.com/Javis603/token-monitor) | `token-monitor` 实时显示 Token 用量、费用和账户额度。用 `token-monitor --version` 查看应用版本。 |

### 与标准 Paseo 共用或隔离数据

本仓库打包的是 [Apache-2.0 第三方分支](https://github.com/maci0/paseo-bun)，将 AUR 的[源码版](https://aur.archlinux.org/packages/paseo-bun)和[预编译版](https://aur.archlinux.org/packages/paseo-bun-bin)合并为一个 Nix 属性。配方使用上游完整的 Linux x64 桌面归档，保留 `-bun.N` 修订号，把桌面程序与同版本后台放在一起。标准版仍可使用 `paseo` 和 `paseo-server` 两个命令名。

两版默认共享 `~/.paseo`。单独试用时，请为两个 Bun 命令设置相同的独立 `PASEO_HOME`。打开桌面可能启动或复用后台，关闭窗口后后台可能继续运行。避免让两个后台同时写入同一数据目录。

该分支缺少部分 Electron IPC、内嵌 Chromium 自动化和更新器功能。尚无同机对照测试，无法确认内存或 Token 节省幅度。

### Token Monitor

Linux 桌面版会读取已启用工具的本地会话记录。单机使用无需配置同步中心。配方从上游 AppImage 中取出应用，用 nixpkgs 的 Electron 启动。为保留工作区和会话分组，应用内部使用[上游定制的 tokscale](https://github.com/Javis603/token-monitor/blob/v0.109.0/scripts/vendor/tokscale.json)，不占用 PATH 中的 `tokscale` 命令。

在仓库根目录查看当前锁定的应用版本，再启动桌面。第一条命令无需图形会话。仓库每日检查 Linux 稳定版。

```bash
nix eval --raw .#token-monitor.version
nix run .#token-monitor
```

## HarmonyOS 开发工具

只用命令行时，准备 [华为下载中心](https://developer.huawei.com/consumer/cn/download/) 的 **Command Line Tools for Linux (x86)** 压缩包（表中简称 CLT）即可。仅 Studio 还需要 Mac x86 版的 IDE 资源。包和命令都不会修改 shell 启动文件，Node、Java、SDK 环境只在工具进程中设置。

所有条目都可通过 flake 和 overlay 使用。其中 `ohos-sdk`、`hokit` 也对公共 NUR 开放。先核对[固定的归档名和 SHA-256](pkgs/deveco-studio/versions.json)，将所需 ZIP 以原名导入 Nix store。已有 `hdx` 登录时可用下面的命令下载 CLT 和 Studio。私有仓库和插件的 ZIP 需单独导入。

| 软件包或输出 | 需导入的华为 ZIP | 用途 |
| --- | --- | --- |
| [`deveco-studio`](pkgs/deveco-studio/default.nix) | CLT + Studio (Mac x86) | 用 `devecostudio` 或桌面入口启动 Linux 移植版。与下列工具共用一份 SDK。 |
| [`deveco-command-line-tools`](pkgs/deveco-command-line-tools/default.nix) | CLT | 提供 `hvigorw`、`ohpm`、`hdc`、`hstack`、`codelinter` 和 `arkts-lsp`。 |
| [`deveco-command-line-tools^extras`](pkgs/deveco-command-line-tools/default.nix) | CLT | 按需启用 `api-compat`、`appanalyzer`、`codescanner` 和 `arktsdoc`。 |
| [`deveco-cli`](pkgs/deveco-cli/default.nix) | CLT | 用 `devecocli` 创建和构建工程。跟踪 npm 稳定版。 |
| [`hdc`](pkgs/deveco-command-line-tools/hdc.nix) | CLT | 只提取设备调试工具及所需库。用 `hdc list targets` 查看设备。 |
| [`deveco-sdk`](pkgs/deveco-command-line-tools/sdk.nix) | CLT | 在 `share/sdk/default` 下提供含 OpenHarmony 和 HMS 的 HarmonyOS SDK。 |
| [`deveco-emulator`](pkgs/deveco-command-line-tools/emulator.nix) | CLT | 用 `hemulator -license` 查看协议。设备镜像需另行获取。 |
| [`deveco-testing-hypium`](pkgs/deveco-testing-hypium/default.nix) | CLT | 用 `hypium-python` 执行 UI 测试。内含独立 Python 环境和 `hdc`。 |
| [`deveco-code-plugin`](pkgs/deveco-plugins/default.nix) | DevEco Code Plugin | 在 Studio 中显示为 CodeGenie。补齐 Linux x86_64 的 LanceDB 模块。 |
| [`deveco-ascf-plugin`](pkgs/deveco-plugins/default.nix) | ASCF Plugin | 在 Studio 中显示为 ASCF Support。提供元服务工程模板和小程序转换工具。 |
| [`ohpm-repo`](pkgs/ohpm-repo/default.nix) | ohpm-repo | 用 `ohpm-repo install` 初始化私有仓库。服务需显式启动。 |
| [`hdx`](pkgs/hdx/default.nix) | — | 可选下载助手。仓库使用 Wine 运行 Windows 客户端。 |
| [`ohos-sdk`](pkgs/ohos-sdk/default.nix) | — | NUR 公共 OpenHarmony SDK，无需华为登录。见[交叉编译示例](docs/接口.md#ohos-sdk)。 |
| [`hokit`](pkgs/hokit/default.nix) | — | NUR 桌面工具，运行 `hokit`，优先使用 PATH 中的 `hdc`，需允许非自由包。 |

Linux 版移除了 Mac 安装包内置的 CodeGenie。两个插件按需启用。启用 ASCF 时，Studio 使用独立的插件目录，以便写入模板配置。详见[安装 Studio 插件](docs/接口.md#安装-studio-插件)。

```bash
nix run .#fetch-deveco -- --component cli
nix run .#hdc -- -v
nix shell .#deveco-command-line-tools -c hvigorw --version
nix run .#deveco-cli -- create --app-name Hello
```

手动导入使用 `nix store add --mode flat /path/to/file.zip`。同时安装基础工具和扩展命令可运行 `nix profile add '.#deveco-command-line-tools^out,extras'`，其中已包含 `hdc`。工程构建和测试示例见 [DevEco 安装与接口](docs/接口.md#deveco-studio)。

## 其他软件包

以下示例使用 [overlay](overlay.nix)。Qoder 和 Trae CN 支持通过 `override` 设置启动参数，WhiteSur 暴露了可直接引用的资源路径。用法见[包级接口](docs/接口.md#2-公共软件包)。

| 软件包 | 上游 | 打包与使用说明 |
| --- | --- | --- |
| [`pkgs.crm`](pkgs/crm/default.nix) | [crm](https://github.com/wtklbm/crm) | 用 `buildRustPackage` 和已提交的 `Cargo.lock` 构建。[AUR 配方](https://aur.archlinux.org/packages/crm) 在构建时运行 `cargo update -w`。 |
| [`pkgs.docker-easyconnect`](pkgs/docker-easyconnect/default.nix) | [hagb/docker-easyconnect](https://github.com/docker-easyconnect/docker-easyconnect) | `dockerTools.pullImage` 按 digest 固定 linux/amd64 GUI 镜像，不在宿主机安装深信服 deb。上游映射本机 `5901`、`1080`、`8888` 端口。OCI 标签手动更新。 |
| [`pkgs.animeko`](pkgs/animeko/default.nix) | [Animeko](https://github.com/open-ani/animeko) | 用 `fetchurl` 固定官方 AppImage，`wrapType2` 封装 `animeko`，`makeDesktopItem` 配合原图标生成菜单，不执行 `animeko-appimage` 的 PKGBUILD。 |
| [`pkgs.botmux`](pkgs/botmux/default.nix) | [Botmux](https://github.com/deepcoldy/botmux) | 用 `fetchurl` 获取官方 ELF，并把 `tmux` 加入 PATH。 |
| [`pkgs.claude-cage`](pkgs/claude-cage/default.nix) | [Claude Cage](https://github.com/Lee-xeo/Claude-Cage) | 解包官方 amd64 deb，向 PATH 加入 QEMU、OpenSSH 和 Git。每周跟踪 GitHub 发行版，独立于 `claude-cage-bin`。 |
| [`pkgs.cc-switch`](pkgs/cc-switch/default.nix) | [CC Switch](https://github.com/farion1231/cc-switch) | 从源码构建。Linux 托盘快捷面板支持应用内开关，也可用 `enableLinuxQuickPanelByDefault` 设置打包默认值。 |
| [`pkgs.qoder-cn`](pkgs/qoder-cn/default.nix) | [Qoder CN](https://qoder.com.cn) | 共用配方解包中国版 `Qoder-CN-linux-amd64.deb`。支持 `extraFlags`，需允许非自由包。 |
| [`pkgs.qoder`](pkgs/qoder/default.nix) | [Qoder](https://qoder.com) | 共用配方解包国际版 `Qoder-linux-amd64.deb`。支持 `extraFlags`，需允许非自由包。 |
| [`pkgs.trae-cn`](pkgs/trae-cn/default.nix) | [Trae CN](https://www.trae.com.cn/) | 中国版 `TRAE_CN-linux-x64.deb` 支持 `extraFlags`，需允许非自由包。每日检查 CDN 构建号，国际版复用 `nur.repos.lonerOrz.trae`。 |
| [`pkgs.xjtutoolbox`](pkgs/xjtutoolbox/default.nix) | [XJTUToolBox](https://github.com/yan-xiaoo/XJTUToolBox) | 直接使用上游 AppImage，省去拆解 AUR 使用的 pacman 包。 |
| [`pkgs.xjtu-course-genius`](pkgs/xjtu-course-genius/default.nix) | [XJTU Course Genius](https://github.com/Hz162/XJTU-Course-Genius) | 直接获取 GitHub 发行版的 deb，无需依赖 AUR 仓库。 |
| [`pkgs.xjtu-dzhz`](pkgs/xjtu-dzhz/default.nix) | [岱宗盒子](https://github.com/xjtu-dzhz/dzhz) | 保留岱宗盒子 amd64 deb 的启动器与桌面入口，复用 nixpkgs 的 Java 和系统库。 |
| [`pkgs.grub-theme-dedsec`](pkgs/grub-theme-dedsec/default.nix) | [DedSec](https://github.com/VandalByte/dedsec-grub2-theme) | 也可使用 `nixosModules.grub-theme-dedsec`。背景、分辨率和图标可配置，默认采用 `fuckery`、1440p 和彩色图标。 |
| [`pkgs.tela-icon-theme`](pkgs/tela-icon-theme/default.nix) | [Tela](https://github.com/vinceliuice/Tela-icon-theme) | 只安装标准色 `Tela` 目录，不改色，也不安装 `Tela-dark` 或 `Tela-light`。 |
| [`pkgs.typora`](pkgs/typora/default.nix) | [Typora with plugins](https://aur.archlinux.org/packages/typora-free-with-plugin) | 固定免费 beta 和[插件来源](pkgs/typora/sources.nix)，用户配置保存在主目录。支持覆盖来源、插件和启动参数，需允许非自由包。见[测试与用法](docs/typora.md)。 |

```bash
nix --extra-experimental-features 'nix-command flakes' build --no-link .#animeko
nix --extra-experimental-features 'nix-command flakes' build --no-link .#typora
```

## 壁纸

| 软件包 | 上游 | 内容 |
| --- | --- | --- |
| [`pkgs.breath-wallpapers`](pkgs/breath-wallpapers/default.nix) | [Breath](https://github.com/manjaro-contrib/artwork-themes-breath) | 将 Bamboo、Bamboo at Night、North 和 Foreland 安装到 `share/wallpapers`。[Manjaro 镜像](https://code.manjaro.org/artwork/breath) |
| [`pkgs.endeavouros-wallpapers`](pkgs/endeavouros-wallpapers/default.nix) | [EndeavourOS Branding](https://github.com/endeavouros-team/Branding) | 将当前官方默认壁纸和浅色壁纸安装到 `share/wallpapers`。 |
| [`pkgs.endeavouros-community-wallpapers`](pkgs/endeavouros-community-wallpapers/default.nix) | [Community wallpapers](https://github.com/EndeavourOS-Community-Editions/Community-wallpapers) | 将 classic 与 community 两套壁纸安装到 `share/wallpapers`。 |
| [`pkgs.whitesur-kde`](pkgs/whitesur-kde/default.nix) | [WhiteSur KDE](https://github.com/vinceliuice/WhiteSur-kde) | 从 `wallpaper/WhiteSur` 安装浅色和深色 `3840x2160.jpg` 壁纸，并从 `aurorae/main/WhiteSur/` 安装 `WhiteSur` 窗口装饰。 |

## Cachix

公开缓存 `jimmywang0417` 提供可再分发的 `x86_64-linux` 构建。 [打开 Cachix 缓存](https://app.cachix.org/cache/jimmywang0417)

安装 Cachix CLI 后，可为所有符合条件的软件包启用缓存。 [Cachix 使用文档](https://docs.cachix.org/using-a-cache)

```bash
cachix use jimmywang0417
```

Nix 在 store 路径一致时直接下载构建产物。直接使用本仓库的 flake 会采用仓库锁定的 nixpkgs。通过 NUR 使用时，调用方的 nixpkgs 版本和软件包参数也会影响缓存命中。

缓存未命中时，Nix 会查询其他缓存，并可在本地构建。如果缓存中有路径记录但下载失败，可以使用 [`--fallback`](https://nix.dev/manual/nix/latest/command-ref/conf-file.html#conf-fallback) 回退到本地构建。构建所需的源文件和依赖仍须可用。

```bash
nix build --fallback --no-link .#paseo-tray
```

<details>
<summary>NixOS 声明式配置</summary>

把以下设置加入 NixOS 配置，再重建系统。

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

推送到 `main` 或手动触发时，[Cachix 工作流](.github/workflows/cachix.yml)会发布可再分发的构建。自动更新成功后，只有 `main` 相比更新开始时有新提交，才会启动缓存构建。仓库变量 `CACHIX_CACHE_NAME` 指向 `jimmywang0417`，上传凭据保存在仓库密钥 `CACHIX_AUTH_TOKEN`。

## 自动更新

[更新工作流](.github/workflows/update.yml) 每周检查 [updates.nix](updates.nix) 中的全部条目，每日另查 Token Monitor、Git 提交、HTTP 版本和 GitHub 版本字段。主题与壁纸由本仓库跟踪，调用方只需引用输出。

工作流逐包更新和检查。某个包更新或构建失败时，保留该包的原版本，在 Actions 摘要中列出失败项，然后继续处理下一个包。通过检查的改动合成一次提交推送。若有失败且没有可提交的改动，任务会标记为失败。所有包都已是最新版本时，任务正常结束。

提交前，工作流会构建有改动的 `ohos-sdk` 和设置了 `tagPrefix` 或 `cargoLock` 的包。DevEco CLI 和 Hypium 更新会运行无需华为登录的测试。[受限 ZIP 更新](docs/接口.md#deveco-studio)需在本地准备归档和华为公布的 SHA-256。每周的 Typora 插件更新还会运行布局、运行时和图形测试。

[补丁维护](docs/补丁维护.md) 每天只读对比 AUR、GitHub 和 Nixpkgs。Paseo Tray、DSH GTK 和 CC Switch 更新时会在隔离目录修补并构建。DevEco 只自动验证公开的布局和补丁。修复有歧义时保留旧版，只有最后的发布任务有仓库写权限。
