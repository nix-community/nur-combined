# AI 编程工具补包 TODO

2026-12-16 · x86_64-linux · 199 组。167 组共 351 个 AUR 名称，另有 32 组无对应包或不适用。勾选表示本轮已作出处置，空框保留复核条件。单个属性可以覆盖多个渠道，复用仅指列明的功能和平台。

**新增 13 组**（15 个 AUR 名称），**复用 111 组**（276 个 AUR 名称），**待核 13 组**（15 个 AUR 名称），**暂缓 30 组**（45 个 AUR 名称），**无包 32 组**（0 个 AUR 名称）。

## 核查范围与读法

- 重新查询 [AUR RPC](https://aur.archlinux.org/rpc/) 的 351 个包。相较交接快照，opencode-git 变为 `2.5.1.r5719.g34daa57-1`，ampcode 变为 `0.0.1797350443_g96fc4e-1`。包名链接指向动态页面。构建版本以各自上游发行和固定哈希为准。
- 对照 [Nixpkgs unstable 39b5f66](https://github.com/NixOS/nixpkgs/tree/39b5f66b5e5b20ccd09f8bb68dfb44126068fe94)、[NUR 索引](https://nur.nix-community.org/index.json)、[注册列表](https://github.com/nix-community/NUR/blob/main/repos.json)、[合并仓库目录](https://github.com/nix-community/nur-combined/tree/aa249caae27cbabd402652788c1adc9e38663471/repos) 及 [Numtide 索引](https://numtide.github.io/llm-agents.nix/packages.json)。核对注册表中 624 个仓库，其中 622 个来自合并目录，另查 [1235467 的文件树](https://github.com/1235467/nurpkgs/tree/908fc50afda04a55ab6febadf1c3002d5e1ad6e3) 和 [shymega 的空树](https://github.com/shymega/nixfigs-nur/commit/576fbc442280a582a6f8a23254cd371aefa0d902)。对优先级、待核及独立桌面等候选另查开放 PR、上游和第三方配方。按项目来源、旧名、命令和 Provides 排除同名误报。未检出不保证不存在个人配方。
- `pkgs.*` 指上述 unstable 的属性，已求值版本与平台。NUR 例子对应 `pkgs.nur.repos.<用户名>.<属性>`。`llm-agents#名称` 展开为 `github:numtide/llm-agents.nix#名称`，`herdr-nix#名称` 展开为 `github:lorenzorapetti/herdr-nix#名称`。第三方引用仅核对索引或代码，未逐个构建。PR 不作为已发布包。
- [新增包接口与限制](接口.md#ai-编程工具)、[版本源](../updates.nix) 及[验收记录](#验收记录)。不执行 PKGBUILD，不安装服务、登录账号或修改个人配置。

## 01 · Paseo、T3 Code 与 Orca

- [x] **[T001 · 新增 · Paseo Bun 桌面套件](https://github.com/maci0/paseo-bun) · P0**。[`paseo-bun`](../pkgs/paseo-bun/default.nix) 0.21.3-bun.1。保留 Tauri、Elysia、AOT 和同版本后台。已有独立 flake 明确排除了桌面。 [配方依据](https://github.com/h0cheung/nix-packages/blob/main/pkgs/paseo-bun/default.nix)
  - AUR [`paseo-bun-bin`](https://aur.archlinux.org/packages/paseo-bun-bin)、[`paseo-bun`](https://aur.archlinux.org/packages/paseo-bun)
- [x] **[T002 · 新增 · Paseo 托盘](https://github.com/ArcticLampyrid/paseo-tray) · P1**。[`paseo-tray`](../pkgs/paseo-tray/default.nix) 0-unstable-2026-12-07。独立 Rust 托盘。上游仅有 Git 渠道，锁定提交及其 Cargo.lock，默认不接管 daemon。
  - AUR [`paseo-tray-git`](https://aur.archlinux.org/packages/paseo-tray-git)
- [x] **[T003 · 复用 · Paseo 官方桌面](https://paseo.sh)**。[`pkgs.paseo-desktop`](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/pa/paseo-desktop) 0.21.1。复用官方桌面，edge、nightly 和 Git 渠道不另设入口。
  - AUR [`paseo`](https://aur.archlinux.org/packages/paseo)、[`paseo-bin`](https://aur.archlinux.org/packages/paseo-bin)、[`paseo-desktop-bin`](https://aur.archlinux.org/packages/paseo-desktop-bin)、[`paseo-desktop-bin-edge`](https://aur.archlinux.org/packages/paseo-desktop-bin-edge)、[`paseo-desktop-git`](https://aur.archlinux.org/packages/paseo-desktop-git)、[`paseo-desktop-git-bin`](https://aur.archlinux.org/packages/paseo-desktop-git-bin)
- [x] **[T004 · 复用 · Paseo 官方 CLI](https://github.com/getpaseo/paseo/tree/main/packages/cli)**。[`pkgs.paseo`](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/pa/paseo) 0.21.1。标准 CLI 和后台独立于 T001 的第三方分支。
  - AUR [`paseo-cli`](https://aur.archlinux.org/packages/paseo-cli)、[`paseo-cli-edge`](https://aur.archlinux.org/packages/paseo-cli-edge)、[`paseo-cli-git`](https://aur.archlinux.org/packages/paseo-cli-git)、[`paseo-cli-git-bin`](https://aur.archlinux.org/packages/paseo-cli-git-bin)
- [x] **[T005 · 暂缓 · Paseo CLI 的 Bun 运行方式](https://github.com/getpaseo/paseo/tree/main/packages/cli)**。使用 getpaseo/paseo CLI，和 maci0 桌面分支分开。只在验证出独立价值后考虑。 [配方依据](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/pa/paseo)
  - AUR [`paseo-cli-bun`](https://aur.archlinux.org/packages/paseo-cli-bun)
- [x] **[T006 · 无包 · Paseo Hub](https://github.com/getpaseo/hub)**。无单独的同源 AUR 包，已有 `pkgs.paseo-hub`。 [配方依据](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/pa/paseo-hub)
- [x] **[T007 · 无包 · Paseo Relay](https://github.com/getpaseo/paseo-relay)**。无单独的同源 AUR 包，已有 `pkgs.paseo-relay`。 [配方依据](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/pa/paseo-relay)
- [x] **[T008 · 复用 · T3 Code 标准桌面与开发渠道](https://github.com/pingdotgg/t3code)**。[`llm-agents#t3code-desktop`](https://github.com/numtide/llm-agents.nix/tree/main/packages/t3code-desktop) 。稳定桌面覆盖主用途，不追 nightly。
  - AUR [`t3code-bin`](https://aur.archlinux.org/packages/t3code-bin)、[`t3code-git`](https://aur.archlinux.org/packages/t3code-git)、[`t3code-nightly-bin`](https://aur.archlinux.org/packages/t3code-nightly-bin)、[`t3-code-git`](https://aur.archlinux.org/packages/t3-code-git)
- [x] **[T009 · 复用 · T3 Code 命令行与容器](https://github.com/pingdotgg/t3code)**。[`llm-agents#t3code`](https://github.com/numtide/llm-agents.nix/tree/main/packages/t3code) 0.1.14。复用服务端和 CLI，容器另按部署需求处理。
  - AUR [`t3-code-cli-bin`](https://aur.archlinux.org/packages/t3-code-cli-bin)、[`t3-code-docker`](https://aur.archlinux.org/packages/t3-code-docker)
- [ ] **[T010 · 待核 · T3 Code Libre](https://github.com/realazizk/t3code-libre) · P2**。v0.1.14-1 移除了登录和 T3 Connect，仍支持尾网 HTTP 配对。标准版已到 0.1.16，修改仓未找到明确覆盖补丁的许可，暂不分发。 [配方依据](https://github.com/realazizk/t3code-libre/blob/main/PKGBUILD)
  - AUR [`t3-code-libre-bin`](https://aur.archlinux.org/packages/t3-code-libre-bin)
- [x] **[T011 · 复用 · T3 项目迁移工具 t3rry](https://github.com/alcxyz/t3rry)**。[`github:alcxyz/t3rry#default`](https://github.com/alcxyz/t3rry/blob/main/flake.nix)。已有可复用的 flake 输出。
  - AUR [`t3rry-bin`](https://aur.archlinux.org/packages/t3rry-bin)
- [x] **[T012 · 暂缓 · AE Code，T3 分支](https://github.com/SelfRef/ae-code)**。原 URL 已重定向到 [SelfRef/t3code-aecode](https://github.com/SelfRef/t3code-aecode)。有跨助手记忆、MCP 配置与 Linux 桌面制品，但仓库已归档，最后发布 v2026.11.15.1。
  - AUR [`ae-code`](https://aur.archlinux.org/packages/ae-code)、[`ae-code-bin`](https://aur.archlinux.org/packages/ae-code-bin)、[`ae-code-git`](https://aur.archlinux.org/packages/ae-code-git)
- [x] **[T013 · 复用 · Orca 编程工作区](https://github.com/stablyai/orca)**。[`nur.repos.MCSeekeri.orca`](https://github.com/nix-community/nur-combined/tree/main/repos/MCSeekeri/pkgs/orca)。1.4.308 为编程工作区，排除读屏器和切片器。
  - AUR [`stably-orca`](https://aur.archlinux.org/packages/stably-orca)、[`stably-orca-bin`](https://aur.archlinux.org/packages/stably-orca-bin)、[`stably-orca-git`](https://aur.archlinux.org/packages/stably-orca-git)、[`onorca-bin`](https://aur.archlinux.org/packages/onorca-bin)、[`orca-ade-bin`](https://aur.archlinux.org/packages/orca-ade-bin)、[`orca-ide-bin`](https://aur.archlinux.org/packages/orca-ide-bin)

## 02 · Herdr 及其扩展

- [x] **[T014 · 复用 · Herdr TUI](https://herdr.dev)**。[`pkgs.herdr`](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/he/herdr) 0.9.5。已有 x86_64-linux 主程序，对应渠道合并。
  - AUR [`herdr`](https://aur.archlinux.org/packages/herdr)、[`herdr-bin`](https://aur.archlinux.org/packages/herdr-bin)、[`herdr-git`](https://aur.archlinux.org/packages/herdr-git)
- [x] **[T015 · 复用 · Herdr Core](https://github.com/herdrdev/herdr-core)**。[`pkgs.herdr-core`](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/he/herdr-core) 0.1.23。已有 x86_64-linux 主程序，对应渠道合并。
  - AUR [`herdr-core`](https://aur.archlinux.org/packages/herdr-core)、[`herdr-core-bin`](https://aur.archlinux.org/packages/herdr-core-bin)
- [x] **[T016 · 复用 · Herdr 桌面](https://github.com/herdrdev/herdr-app)**。[`pkgs.herdr-desktop`](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/he/herdr-desktop) 0.1.21。已有 x86_64-linux 主程序，对应渠道合并。
  - AUR [`herdr-app`](https://aur.archlinux.org/packages/herdr-app)、[`herdr-app-bin`](https://aur.archlinux.org/packages/herdr-app-bin)
- [x] **[T017 · 新增 · Herdr Corral](https://github.com/xifan2333/herdr-corral) · P1**。[`herdr-corral`](../pkgs/herdr-corral/default.nix) 0.1.11。[herdr-nix 插件集](https://github.com/lorenzorapetti/herdr-nix/blob/main/pkgs/herdr-plugins/default.nix) 未包含此文件、SCM 和 GitHub 侧栏。用同标签源码补齐缺失的初始化脚本。 [配方依据](https://github.com/xifan2333/herdr-corral/blob/main/Cargo.toml)
  - AUR [`herdr-corral-bin`](https://aur.archlinux.org/packages/herdr-corral-bin)
- [ ] **[T018 · 待核 · Herdr Workspace Manager](https://github.com/razajamil/herdr-plugin-workspace-manager)**。上游 0.8.0 支持 Linux，发布不含 Linux 二进制，启动 shim 在首次使用编译。现有配置仅声明 macOS，需先验证 Linux 插件事件和只读目录下的启动。 [配方依据](https://github.com/albandiguer/dotfiles/blob/main/home/programs/herdr.nix)
  - AUR [`herdr-workspace-manager`](https://aur.archlinux.org/packages/herdr-workspace-manager)
- [x] **[T019 · 复用 · Herdr 扩展 · auto-title](https://github.com/kryptamine/herdr-auto-title)**。[`herdr-nix#herdr-auto-title`](https://github.com/lorenzorapetti/herdr-nix/blob/main/pkgs/herdr-plugins/default.nix)。插件集已导出，按需链接到 Herdr。
  - AUR [`herdr-auto-title-bin`](https://aur.archlinux.org/packages/herdr-auto-title-bin)
- [x] **[T020 · 复用 · Herdr 扩展 · bar](https://github.com/jeffarese/herdr-bar)**。[`herdr-nix#herdr-bar`](https://github.com/lorenzorapetti/herdr-nix/blob/main/pkgs/herdr-plugins/default.nix)。插件集已导出，按需链接到 Herdr。
  - AUR [`herdr-bar-bin`](https://aur.archlinux.org/packages/herdr-bar-bin)
- [x] **[T021 · 复用 · Herdr 扩展 · dagr](https://github.com/aemrebarut/herdr-dagr)**。[`herdr-nix#herdr-dagr`](https://github.com/lorenzorapetti/herdr-nix/blob/main/pkgs/herdr-plugins/default.nix)。插件集已导出，按需链接到 Herdr。
  - AUR [`herdr-dagr-bin`](https://aur.archlinux.org/packages/herdr-dagr-bin)
- [x] **[T022 · 复用 · Herdr 扩展 · file-viewer](https://github.com/smarzban/herdr-file-viewer)**。[`herdr-nix#herdr-file-viewer`](https://github.com/lorenzorapetti/herdr-nix/blob/main/pkgs/herdr-plugins/default.nix)。插件集已导出，按需链接到 Herdr。
  - AUR [`herdr-file-viewer-bin`](https://aur.archlinux.org/packages/herdr-file-viewer-bin)
- [x] **[T023 · 复用 · Herdr 扩展 · mirror](https://github.com/nikok6/herdr-mirror)**。[`herdr-nix#herdr-mirror`](https://github.com/lorenzorapetti/herdr-nix/blob/main/pkgs/herdr-plugins/default.nix)。插件集已导出，按需链接到 Herdr。
  - AUR [`herdr-mirror-bin`](https://aur.archlinux.org/packages/herdr-mirror-bin)
- [x] **[T024 · 复用 · Herdr 扩展 · navigator](https://github.com/thanhdat77/herdr-navigator)**。[`herdr-nix#herdr-navigator`](https://github.com/lorenzorapetti/herdr-nix/blob/main/pkgs/herdr-plugins/default.nix)。插件集已导出，按需链接到 Herdr。
  - AUR [`herdr-navigator-bin`](https://aur.archlinux.org/packages/herdr-navigator-bin)
- [x] **[T025 · 复用 · Herdr 扩展 · nvim](https://github.com/ChmaraX/herdr-nvim)**。[`herdr-nix#herdr-nvim`](https://github.com/lorenzorapetti/herdr-nix/blob/main/pkgs/herdr-plugins/default.nix)。插件集已导出，按需链接到 Herdr。
  - AUR [`herdr-nvim-bin`](https://aur.archlinux.org/packages/herdr-nvim-bin)
- [x] **[T026 · 复用 · Herdr 扩展 · reviewr](https://github.com/persiyanov/herdr-reviewr)**。[`herdr-nix#herdr-reviewr`](https://github.com/lorenzorapetti/herdr-nix/blob/main/pkgs/herdr-plugins/default.nix)。插件集已导出，按需链接到 Herdr。
  - AUR [`herdr-reviewr-bin`](https://aur.archlinux.org/packages/herdr-reviewr-bin)
- [x] **[T027 · 复用 · Herdr 扩展 · sidebar](https://github.com/alexarthurs/herdr-sidebar)**。[`herdr-nix#herdr-sidebar`](https://github.com/lorenzorapetti/herdr-nix/blob/main/pkgs/herdr-plugins/default.nix)。插件集已导出，按需链接到 Herdr。
  - AUR [`herdr-sidebar-bin`](https://aur.archlinux.org/packages/herdr-sidebar-bin)
- [x] **[T028 · 新增 · Thyra](https://github.com/Yubo-Cao/thyra) · P1**。[`thyra`](../pkgs/thyra/default.nix) 0.12.0。单独安装 Linux PWA 服务端。与 Herdr 0.9.x 协议 22 联用，保留字体许可，不捆绑后端或注册服务。
  - AUR [`thyra-bin`](https://aur.archlinux.org/packages/thyra-bin)
- [x] **[T029 · 复用 · Roamgate](https://github.com/powerfooI/roamgate)**。[`herdr-nix#herdr-roamgate`](https://github.com/lorenzorapetti/herdr-nix/blob/main/pkgs/herdr-plugins/herdr-roamgate.nix)。插件集已导出，按需链接到 Herdr。
  - AUR [`roamgate-bin`](https://aur.archlinux.org/packages/roamgate-bin)
- [x] **[T030 · 复用 · Alma](https://alma.now/)**。[`nur.repos.MCSeekeri.alma`](https://github.com/nix-community/nur-combined/tree/main/repos/MCSeekeri/pkgs/alma)。0.4.2642，已覆盖图形客户端。
  - AUR [`alma-desktop`](https://aur.archlinux.org/packages/alma-desktop)
- [x] **[T031 · 复用 · Sheprd](https://github.com/sheprd-labs/sheprd)**。[`github:sheprd-labs/sheprd#sheprd`](https://github.com/sheprd-labs/sheprd/blob/main/flake.nix)。原生 GPUI 客户端，使用独立 Herdr 后台。
  - AUR [`sheprd`](https://aur.archlinux.org/packages/sheprd)、[`sheprd-bin`](https://aur.archlinux.org/packages/sheprd-bin)
- [x] **[T032 · 新增 · HC TUI](https://github.com/followcat/hc-tui)**。[`hc-tui`](../pkgs/hc-tui/default.nix) 0.1.36。直连 hc 的非官方分栏终端，复用桌面会话文档。上游测试 hc 0.1.23，AUR 仍为 0.1.32。
  - AUR [`hc-tui-bin`](https://aur.archlinux.org/packages/hc-tui-bin)

## 03 · 远控、消息桥与手机端

- [x] **[T033 · 新增 · HAPI](https://github.com/tiann/hapi)**。[`hapi`](../pkgs/hapi/default.nix) 0.37.3。锁定 tiann/hapi 稳定版的单一 Linux 程序。个人配方停在 0.26.0，[Runner 模块](https://github.com/Nicholasjl/yoga-nixos/blob/main/hapi-runner.nix) 内嵌 0.35.1 并启用 nix-ld，没有通用输出。排除同名 AUR hapi。 [配方依据](https://github.com/cu1ch3n/nixbook/blob/main/pkgs/hapi.nix)
  - AUR [`hapi-git`](https://aur.archlinux.org/packages/hapi-git)
- [x] **[T034 · 复用 · Happy CLI](https://github.com/slopus/happy)**。[`llm-agents#happy-coder`](https://github.com/numtide/llm-agents.nix/tree/main/packages/happy-coder) 1.2.8。Linux 索引已收录同源主程序。
  - AUR [`happy-cli`](https://aur.archlinux.org/packages/happy-cli)、[`happy-cli-git`](https://aur.archlinux.org/packages/happy-cli-git)
- [x] **[T035 · 无包 · Yep Anywhere](https://github.com/kzahel/yepanywhere)**。可选的 Linux npm 服务端。未找到同项目 AUR 包。
- [x] **[T036 · 无包 · Heeler](https://github.com/ZingerLittleBee/Heeler)**。移动端项目，不列入 Linux 桌面打包。
- [x] **[T037 · 无包 · HAPI 鸿蒙客户端](https://github.com/miuiadmin/hapi-hmos)**。HarmonyOS 客户端，单独参考。
- [x] **[T038 · 无包 · HAPI Android](https://github.com/tiann/hapi/tree/main/android)**。移动客户端和 Linux Hub 分开。
- [x] **[T039 · 无包 · Paseo Android](https://github.com/getpaseo/paseo/releases)**。Android APK 不纳入 Linux 打包。
- [x] **[T040 · 新增 · CodexHub 飞书桥](https://github.com/happy-loki/codexhub) · P0**。[`codexhub`](../pkgs/codexhub/default.nix) 0.4.31。happy-loki 的 IM 桥，改用系统 GTK 3，保留桌面入口和必要的 libtiff.so.5。与 T041 不同。
  - AUR [`codexhub-bin`](https://aur.archlinux.org/packages/codexhub-bin)
- [x] **[T041 · 暂缓 · 另一款 CodexHub](https://github.com/Jurio0304/CodexHub)**。[v0.6.0](https://github.com/Jurio0304/CodexHub/releases/tag/v0.6.0) 提供 Linux amd64 deb，AUR 停在 0.4.6。此项目管理 SSH 别名、远端 Codex 及技能同步，与 T040 同名。暂缓至能以隔离的远端工作区验证配置迁移。
  - AUR [`codex-hub-bin`](https://aur.archlinux.org/packages/codex-hub-bin)
- [x] **[T042 · 复用 · Botmux](https://github.com/deepcoldy/botmux)**。[`botmux`](../pkgs/botmux/default.nix) 3.72.0。保留原配方，不改 Botmux。
  - AUR [`botmux-bin`](https://aur.archlinux.org/packages/botmux-bin)
- [x] **[T043 · 复用 · CC Connect](https://github.com/chenhg5/cc-connect)**。个人配方已覆盖上游 v1.5.5 的 linux-amd64，检出所链仓库后用 `import ./packages/cc-connect { inherit pkgs; }`，无需另跟 Git 快照。 [配方依据](https://github.com/nemowang2003/nix-config/blob/main/packages/cc-connect/default.nix)
  - AUR [`cc-connect-git`](https://aur.archlinux.org/packages/cc-connect-git)
- [x] **[T044 · 复用 · 飞书 Linux 客户端](https://www.feishu.cn/)**。[`pkgs.feishu`](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/fe/feishu) 7.66.11。复用官方客户端，跟随系统主题的补丁另评估。
  - AUR [`feishu-bin`](https://aur.archlinux.org/packages/feishu-bin)、[`feishu-follow-system`](https://aur.archlinux.org/packages/feishu-follow-system)
- [x] **[T045 · 复用 · 飞书命令行，社区版](https://github.com/riba2534/feishu-cli)**。[`pkgs.feishu-cli`](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/fe/feishu-cli) 1.44.0。对应 riba2534/feishu-cli。
  - AUR [`feishu-cli-bin`](https://aur.archlinux.org/packages/feishu-cli-bin)
- [x] **[T046 · 复用 · Lark CLI](https://github.com/larksuite/cli)**。[`pkgs.lark-cli`](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/la/lark-cli) 1.0.100。对应 larksuite/cli。
  - AUR [`lark-cli-bin`](https://aur.archlinux.org/packages/lark-cli-bin)
- [x] **[T047 · 无包 · Paseo Channels](https://paseo.sh/zh-CN/plugins/weineel/channels)**。未找到独立同源 AUR 包。优先复用宿主插件渠道。
- [x] **[T048 · 无包 · Orca Feishu Bridge](https://orca.dev/plugins/williamscohen/orca-feishu-plugin)**。未找到独立同源 AUR 包。优先复用宿主插件渠道。
- [x] **[T049 · 无包 · Paseo DSH 原生适配器](https://paseo.sh/zh-CN/plugins/liuxing7954/dsh-paseo)**。未找到独立同源 AUR 包。优先复用宿主插件渠道。
- [x] **[T050 · 无包 · Claude Channel Feishu](https://github.com/AnInteger/claude-channel-feishu)**。未找到独立同源 AUR 包。优先复用宿主插件渠道。
- [x] **[T051 · 无包 · DSH Lark](https://github.com/omdsh-dev/dsh-lark)**。未找到独立同源 AUR 包。优先复用宿主插件渠道。
- [x] **[T052 · 无包 · T3 Bridge](https://github.com/HessianZ/t3-bridge)**。AUR 未找到同项目的包。保留上游链接，后续按需补查。
- [x] **[T053 · 无包 · Feishu Codex Bridge](https://github.com/lengjingxu/feishu-codex-bridge)**。AUR 未找到同项目的包。保留上游链接，后续按需补查。
- [x] **[T054 · 无包 · Lark Channel Bridge](https://github.com/zarazhangrui/lark-coding-agent-bridge)**。AUR 未找到同项目的包。保留上游链接，后续按需补查。
- [x] **[T055 · 无包 · Feishu Claude Bridge](https://github.com/PI-33/feishu-claude-bridge)**。AUR 未找到同项目的包。保留上游链接，后续按需补查。
- [x] **[T056 · 暂缓 · Rex by Superlogical](https://www.superlogical.com/rex)**。按此前选择排除。keyring 为辅助包。仅记录。
  - AUR [`rex-bin`](https://aur.archlinux.org/packages/rex-bin)、[`rex-preview-bin`](https://aur.archlinux.org/packages/rex-preview-bin)、[`rex-snapshot-bin`](https://aur.archlinux.org/packages/rex-snapshot-bin)、[`rex-keyring`](https://aur.archlinux.org/packages/rex-keyring)
- [x] **[T057 · 无包 · Bed of Roses](https://github.com/SixHq/bed-of-roses)**。按最初的 Roses 名称追溯，后续已更正为 Paseo。只留记录。

## 04 · DeepSeek Harness、桌面壳与终端

- [x] **[T058 · 复用 · DSH 命令行](https://github.com/deepseek-ai/deepseek-harness)**。[`pkgs.deepseek-harness`](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/de/deepseek-harness) 0.2.3-alpha.4。提供 dsh，排除同名分布式 Shell。
  - AUR [`dsh-bin`](https://aur.archlinux.org/packages/dsh-bin)、[`deepseek-harness-bin`](https://aur.archlinux.org/packages/deepseek-harness-bin)、[`deepseek-harness-bin-autotrack`](https://aur.archlinux.org/packages/deepseek-harness-bin-autotrack)、[`deepseek-harness-cli-git`](https://aur.archlinux.org/packages/deepseek-harness-cli-git)、[`deepseek-harness-git`](https://aur.archlinux.org/packages/deepseek-harness-git)
- [x] **[T059 · 复用 · 官方 DSH 桌面](https://github.com/deepseek-ai/deepseek-harness)**。[`github:Moraxyc/deepseek-harness.nix#dsh-desktop-official`](https://github.com/Moraxyc/deepseek-harness.nix)。已核对官方桌面输出，区别于社区移植。
  - AUR [`deepseek-harness-desktop`](https://aur.archlinux.org/packages/deepseek-harness-desktop)、[`deepseek-harness-desktop-bin`](https://aur.archlinux.org/packages/deepseek-harness-desktop-bin)
- [x] **[T060 · 新增 · DSH GTK 轻量托盘](https://github.com/abcabc0330/dsh-gtk) · P0**。[`dsh-gtk`](../pkgs/dsh-gtk/default.nix) 0.1.4。用 GTK 3、WebKitGTK 4.1 和 Ayatana 编译轻量前端，复用已启动的 dsh web。
  - AUR [`dsh-gtk`](https://aur.archlinux.org/packages/dsh-gtk)
- [x] **[T061 · 新增 · EAC Desktop](https://github.com/Ebony-Vinyl/EAC-Desktop) · P2**。[`deepseek-harness-eac`](../pkgs/deepseek-harness-eac/default.nix) 5.3.6。独立工作台，保留 DSH 内核，侧车改用 nixpkgs Node 24。只选有对应 amd64 deb 的稳定发行。
  - AUR [`deepseek-harness-eac-bin`](https://aur.archlinux.org/packages/deepseek-harness-eac-bin)
- [x] **[T062 · 复用 · DSH Tauri](https://github.com/dsh-tauri/deepseek-harness-desktop)**。[`github:xiongchenyu6/nur-packages#deepseek-harness-desktop`](https://github.com/xiongchenyu6/nur-packages/blob/HEAD/pkgs/deepseek-harness-desktop/package.nix)。同源第三方 flake，未在 NUR main 注册表中确认用户名。
  - AUR [`dsh-tauri-desktop-appimage`](https://aur.archlinux.org/packages/dsh-tauri-desktop-appimage)、[`dsh-tauri-desktop-bin`](https://aur.archlinux.org/packages/dsh-tauri-desktop-bin)
- [x] **[T063 · 复用 · DSH TUI](https://github.com/ccch1mneyyy/dsh-TUI)**。[`nur.repos.jeffguorg.dsh-tui`](https://github.com/nix-community/nur-combined/tree/main/repos/jeffguorg/pkgs/dsh-tui)。0.21.2，独立终端界面。
  - AUR [`dsh-tui-bin`](https://aur.archlinux.org/packages/dsh-tui-bin)、[`dsh-tui-git`](https://aur.archlinux.org/packages/dsh-tui-git)
- [ ] **[T064 · 待核 · DSH Desktop NEXT](https://github.com/anywhere-labs/dsh-desktop)**。社区 Electron NEXT 配方为 2.0.24-next，上游 v2.0.28-next。已有 x64 AppImage 封装，稳定通道和内置服务的更新边界尚不清楚。 [配方依据](https://github.com/OlegSea/nixos-config/blob/HEAD/packages/dsh-desktop-next.nix)
  - AUR [`dsh-next-bin`](https://aur.archlinux.org/packages/dsh-next-bin)
- [ ] **[T065 · 待核 · DSH Desktop Linux](https://github.com/ffyfox/dsh-desktop-linux)**。已有配置固定 ffyfox 0.2.2rc2，上游为 v0.3.0rc2。Linux 包仍为未签名 RC，移植及随包内容的授权范围待确认。 [配方依据](https://github.com/szchan/nixos-config/blob/HEAD/flake.nix)
  - AUR [`dsh-desktop-linux-bin`](https://aur.archlinux.org/packages/dsh-desktop-linux-bin)
- [ ] **[T066 · 待核 · Dataelement 桌面](https://github.com/dataelement/dsh-desktop)**。现有 0.10.0 配方依赖特定官方 Node 指令布局。v0.15.1 无 Linux 发行资产，尚未验证新版原生模块兼容性。 [配方依据](https://github.com/devefx/nix-config/blob/HEAD/pkgs/dsh-desktop/default.nix)
  - AUR [`dsh-desktop-git`](https://aur.archlinux.org/packages/dsh-desktop-git)
- [ ] **[T067 · 待核 · DSH Hyprland](https://github.com/shenli306/dsh-hyprland)**。仅面向 Hyprland。上游没有稳定 Release，README 仍列出 Electron 宿主供给和长时性能验收缺口。
  - AUR [`dsh-hyprland`](https://aur.archlinux.org/packages/dsh-hyprland)
- [x] **[T068 · 暂缓 · DSH SuperAgent 原型](https://github.com/deepseek-ai/dsh-superagent-prototype)**。上游标明是研究原型，作为 DSH 的 GitHub 事件处理扩展，可另接飞书。没有独立稳定发行，需配套仓库权限与团队策略。
  - AUR [`dsh-superagent-prototype-bin`](https://aur.archlinux.org/packages/dsh-superagent-prototype-bin)、[`dsh-superagent-prototype-git`](https://aur.archlinux.org/packages/dsh-superagent-prototype-git)
- [x] **[T069 · 无包 · DSH Bun](https://github.com/evinelias/dsh-bun)**。未匹配同源 AUR 包。独立 Bun、Elysia 与 Tauri 分支已有 [0.2.19 的 Linux amd64 deb](https://github.com/evinelias/dsh-bun/releases/tag/v0.2.19)。核对 deb 和内置 CLI 的 SHA-256，CLI 报告的是 DSH 内核 0.2.3-alpha.4。隔离运行时，回环服务鉴权后的首页与 JS 均返回 200，但默认配置无法解析 `@deepseek-ai/dsh-file-reference`，待插件可正常注册后复核。[上游基准](https://github.com/evinelias/dsh-bun/blob/v0.2.19/README.md) 来自 Windows，不能据此推断 Linux 性能。

## 05 · Paseo 官方目录中的 10 项原生集成

- [x] **[T070 · 复用 · Antigravity](https://paseo.sh/zh-CN/docs/supported-providers/antigravity)**。[`pkgs.antigravity-cli`](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/an/antigravity-cli) 1.5.29。只覆盖 agy，桌面与 ACP 见 T139 和 T120。
  - AUR [`antigravity-cli`](https://aur.archlinux.org/packages/antigravity-cli)
- [x] **[T071 · 复用 · Claude Code](https://paseo.sh/zh-CN/docs/supported-providers/claude-code)**。[`pkgs.claude-code`](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/cl/claude-code) 2.1.345。已有 x86_64-linux 主程序，对应渠道合并。
  - AUR [`claude-code`](https://aur.archlinux.org/packages/claude-code)、[`ya-claude-code`](https://aur.archlinux.org/packages/ya-claude-code)
- [x] **[T072 · 复用 · Codex](https://paseo.sh/zh-CN/docs/supported-providers/codex)**。[`pkgs.codex`](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/co/codex) 0.175.0。仅收录 OpenAI CLI，排除同名其他项目。
  - AUR [`openai-codex-bin`](https://aur.archlinux.org/packages/openai-codex-bin)、[`openai-codex-git`](https://aur.archlinux.org/packages/openai-codex-git)
- [x] **[T073 · 复用 · fx](https://paseo.sh/zh-CN/docs/supported-providers/fx)**。[`pkgs.fx-sh`](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/fx/fx-sh) 0.0.20。已有 x86_64-linux 主程序，对应渠道合并。
  - AUR [`fx-agent-bin`](https://aur.archlinux.org/packages/fx-agent-bin)
- [x] **[T074 · 复用 · GitHub Copilot](https://paseo.sh/zh-CN/docs/supported-providers/github-copilot)**。[`pkgs.github-copilot-cli`](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/gi/github-copilot-cli) 1.0.125。沿用 GitHub CLI，排除 AWS 同名工具和历史 legacy 渠道。
  - AUR [`github-copilot-cli`](https://aur.archlinux.org/packages/github-copilot-cli)、[`github-copilot-cli-bin`](https://aur.archlinux.org/packages/github-copilot-cli-bin)、[`github-copilot-cli-legacy`](https://aur.archlinux.org/packages/github-copilot-cli-legacy)
- [x] **[T075 · 无包 · Hoplite](https://paseo.sh/zh-CN/docs/supported-providers/hoplite)**。AUR 未确认匹配项。
- [x] **[T076 · 复用 · Muse Code](https://paseo.sh/zh-CN/docs/supported-providers/muse-code)**。[`pkgs.muse-code`](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/mu/muse-code) 1.4.28。已有 x86_64-linux 主程序，对应渠道合并。
  - AUR [`muse-code-bin`](https://aur.archlinux.org/packages/muse-code-bin)
- [x] **[T077 · 复用 · Oh My Pi](https://paseo.sh/zh-CN/docs/supported-providers/omp)**。[`pkgs.omp`](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/om/omp) 19.5.1。命令 omp，排除同名音乐播放器。
  - AUR [`oh-my-pi`](https://aur.archlinux.org/packages/oh-my-pi)、[`oh-my-pi-bin`](https://aur.archlinux.org/packages/oh-my-pi-bin)、[`oh-my-pi-git`](https://aur.archlinux.org/packages/oh-my-pi-git)
- [x] **[T078 · 复用 · OpenCode](https://paseo.sh/zh-CN/docs/supported-providers/opencode)**。[`pkgs.opencode`](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/op/opencode) 2.5.0。桌面及扩展单列。
  - AUR [`opencode-bin`](https://aur.archlinux.org/packages/opencode-bin)、[`opencode-beta`](https://aur.archlinux.org/packages/opencode-beta)、[`opencode-git`](https://aur.archlinux.org/packages/opencode-git)、[`opencode-git-bin`](https://aur.archlinux.org/packages/opencode-git-bin)、[`opencode-v2-git`](https://aur.archlinux.org/packages/opencode-v2-git)
- [x] **[T079 · 复用 · Pi](https://paseo.sh/zh-CN/docs/supported-providers/pi)**。[`pkgs.pi-coding-agent`](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/pi/pi-coding-agent) 1.10.0。已有 x86_64-linux 主程序，对应渠道合并。
  - AUR [`pi`](https://aur.archlinux.org/packages/pi)、[`pi-bin`](https://aur.archlinux.org/packages/pi-bin)、[`pi-coding-agent-bin`](https://aur.archlinux.org/packages/pi-coding-agent-bin)、[`pi-coding-agent-git`](https://aur.archlinux.org/packages/pi-coding-agent-git)

## 06 · Paseo 官方目录中的 37 项 ACP 集成

- [x] **[T080 · 复用 · Amp](https://github.com/tao12345666333/amp-acp)**。[`pkgs.amp-cli`](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/am/amp-cli) 0.0.1796068833-g61a0bf。这里是 Sourcegraph Amp，排除同名编辑器。
  - AUR [`ampcode`](https://aur.archlinux.org/packages/ampcode)
- [ ] **[T081 · 待核 · Auggie CLI](https://www.augmentcode.com/)**。已有 `github:ddlees/auggie.flake#auggie`（0.24.0），AUR 已到 1.2.3。需先核实专有新版分发许可和启动器变化。 [配方依据](https://github.com/ddlees/auggie.flake/blob/HEAD/flake.nix)
  - AUR [`auggie`](https://aur.archlinux.org/packages/auggie)
- [x] **[T082 · 新增 · Autohand Code](https://www.autohand.ai/cli/) · P2**。[`autohand-cli`](../pkgs/autohand-cli/default.nix) 0.9.15。取 [code-cli](https://github.com/autohandai/code-cli) 的 Linux x64 程序，排除 ahtraces。COMMERCIAL.md 有额外限制，按 unfree 处理。
  - AUR [`autohand-cli`](https://aur.archlinux.org/packages/autohand-cli)
- [x] **[T083 · 复用 · Cline](https://cline.bot/cli)**。[`pkgs.cline`](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/cl/cline) 3.0.74。已有 x86_64-linux 主程序，对应渠道合并。
  - AUR [`cline-cli`](https://aur.archlinux.org/packages/cline-cli)
- [x] **[T084 · 复用 · Codebuddy Code](https://www.codebuddy.cn/cli/)**。[`llm-agents#codebuddy-code`](https://github.com/numtide/llm-agents.nix/tree/main/packages/codebuddy-code) 2.191.3。对应腾讯 CodeBuddy Code。
  - AUR [`codebuddy-cli`](https://aur.archlinux.org/packages/codebuddy-cli)
- [x] **[T085 · 复用 · CodeWhale](https://codewhale.net/)**。[`github:codewhale-hq/CodeWhale#codewhale`](https://github.com/codewhale-hq/CodeWhale/blob/main/flake.nix)。同一 flake 也导出旧名 deepseek-tui。
  - AUR [`codewhale`](https://aur.archlinux.org/packages/codewhale)、[`codewhale-bin`](https://aur.archlinux.org/packages/codewhale-bin)、[`deepseek-tui-git`](https://aur.archlinux.org/packages/deepseek-tui-git)
- [x] **[T086 · 无包 · Cortex Code](https://docs.snowflake.com/en/user-guide/cortex-code/cortex-code-cli)**。AUR 未匹配，已有 `llm-agents#coco`。 [配方依据](https://github.com/numtide/llm-agents.nix/tree/main/packages/coco)
- [x] **[T087 · 无包 · Corust Agent](https://github.com/Corust-ai/corust-agent-release/releases)**。AUR 未确认匹配项。
- [x] **[T088 · 无包 · crow-cli](https://crow-ai.dev/)**。AUR 未确认匹配项。
- [x] **[T089 · 复用 · Cursor](https://cursor.com/docs/cli/overview)**。[`pkgs.cursor-cli`](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/cu/cursor-cli) 0-unstable-2026-11-22。已有 x86_64-linux 主程序，对应渠道合并。
  - AUR [`cursor-cli`](https://aur.archlinux.org/packages/cursor-cli)
- [x] **[T090 · 无包 · DeepAgents](https://docs.langchain.com/oss/javascript/deepagents/overview)**。已有 Python 相关配方，未确认 Paseo 所指的 JS 版及同源 AUR 包。 [配方依据](https://github.com/ioitiki/tiki-nixpkgs/blob/HEAD/packages/deepagents/package.nix)
- [x] **[T091 · 复用 · Devin CLI](https://cli.devin.ai/docs)**。[`pkgs.devin-cli`](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/de/devin-cli) 3000.14.30821。已有 x86_64-linux 主程序，对应渠道合并。
  - AUR [`devin-cli-bin`](https://aur.archlinux.org/packages/devin-cli-bin)
- [ ] **[T092 · 待核 · DimCode](https://dimcode.dev/docs/acp.html)**。现有 npm 配方为 alpha.31，[Nixpkgs PR #593456](https://github.com/NixOS/nixpkgs/pull/593456) 也跟踪 alpha。稳定版 v0.5.38 单独提供 tar 包，授权和 Web 组件范围待核。 [配方依据](https://github.com/xbpk3t/dots/blob/HEAD/pkgs/dimcode/default.nix)
  - AUR [`dimcode-bin`](https://aur.archlinux.org/packages/dimcode-bin)、[`dimcode-bin-beta`](https://aur.archlinux.org/packages/dimcode-bin-beta)
- [x] **[T093 · 复用 · Dirac](https://dirac.run)**。[`github:develop7/dirac-nix#default`](https://github.com/develop7/dirac-nix)。已有可复用的 flake 输出。
  - AUR [`dirac-cli-git`](https://aur.archlinux.org/packages/dirac-cli-git)
- [x] **[T094 · 复用 · Factory Droid](https://factory.ai/product/cli)**。[`llm-agents#droid`](https://github.com/numtide/llm-agents.nix/tree/main/packages/droid) 1.34.0。Linux 索引已收录同源主程序。
  - AUR [`factory-cli-bin`](https://aur.archlinux.org/packages/factory-cli-bin)
- [x] **[T095 · 无包 · fast-agent](https://fast-agent.ai/acp/)**。AUR 未确认匹配项。
- [ ] **[T096 · 待核 · Gajae Code](https://gajae-code.com)**。[独立 flake](https://github.com/Alexnortung/gajae-code/blob/nix-flake/flake.nix) 导出 `github:Alexnortung/gajae-code/nix-flake#gajae-code`，带原生扩展。分支停在 0.18.0，上游 0.23.0 的 gjc 单文件是否覆盖同一功能待核。 [配方依据](https://github.com/Alexnortung/gajae-code/tree/nix-flake)
  - AUR [`gajae-code-bin`](https://aur.archlinux.org/packages/gajae-code-bin)
- [x] **[T097 · 复用 · Gemini CLI](https://geminicli.com)**。[`pkgs.gemini-cli`](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/ge/gemini-cli) 0.47.0。已有 x86_64-linux 主程序，对应渠道合并。
  - AUR [`gemini-cli-git`](https://aur.archlinux.org/packages/gemini-cli-git)、[`gemini-cli-live-bin`](https://aur.archlinux.org/packages/gemini-cli-live-bin)
- [x] **[T098 · 无包 · GLM Agent](https://github.com/stefandevo/glm-acp-agent)**。AUR 未确认匹配项。与 GLM 数学库、glm-bin、ZCode 分开。
- [x] **[T099 · 复用 · goose](https://block.github.io/goose/)**。[`pkgs.goose-cli`](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/go/goose-cli) 1.60.2。排除同名数据库迁移工具。
  - AUR [`goose-cli`](https://aur.archlinux.org/packages/goose-cli)、[`goose-cli-bin`](https://aur.archlinux.org/packages/goose-cli-bin)
- [x] **[T100 · 复用 · Grok](https://docs.x.ai/build/overview)**。[`pkgs.grok-build`](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/gr/grok-build) 1.0.104。已有 x86_64-linux 主程序，对应渠道合并。
  - AUR [`grok-build`](https://aur.archlinux.org/packages/grok-build)、[`grok-build-bin`](https://aur.archlinux.org/packages/grok-build-bin)、[`grok-build-git`](https://aur.archlinux.org/packages/grok-build-git)
- [x] **[T101 · 复用 · Hermes Agent](https://hermes-agent.nousresearch.com/docs/user-guide/features/acp)**。[`llm-agents#hermes-agent`](https://github.com/numtide/llm-agents.nix/tree/main/packages/hermes-agent) 1.0.3。Linux 索引已收录同源主程序。
  - AUR [`hermes-agent`](https://aur.archlinux.org/packages/hermes-agent)、[`hermes-agent-bin`](https://aur.archlinux.org/packages/hermes-agent-bin)
- [x] **[T102 · 复用 · Junie](https://junie.jetbrains.com/docs/junie-cli-acp.html)**。[`llm-agents#junie`](https://github.com/numtide/llm-agents.nix/tree/main/packages/junie) 4289.5。Linux 索引已收录同源主程序。
  - AUR [`junie-eap`](https://aur.archlinux.org/packages/junie-eap)
- [x] **[T103 · 复用 · Kilo Code](https://kilo.ai/docs/code-with-ai/platforms/cli)**。[`pkgs.kilo`](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/ki/kilo) 7.8.27。已有 x86_64-linux 主程序，对应渠道合并。
  - AUR [`kilo-bin`](https://aur.archlinux.org/packages/kilo-bin)、[`kilo-cli-git`](https://aur.archlinux.org/packages/kilo-cli-git)
- [x] **[T104 · 复用 · Kimi Code CLI](https://github.com/MoonshotAI/kimi-code)**。[`llm-agents#kimi-code`](https://github.com/numtide/llm-agents.nix/tree/main/packages/kimi-code) 2.10.0。优先当前 kimi-code，旧 kimi-cli 仅供迁移对照。
  - AUR [`kimi-code`](https://aur.archlinux.org/packages/kimi-code)、[`kimi-code-bin`](https://aur.archlinux.org/packages/kimi-code-bin)、[`kimi-cli`](https://aur.archlinux.org/packages/kimi-cli)、[`kimi-cli-bin`](https://aur.archlinux.org/packages/kimi-cli-bin)
- [x] **[T105 · 复用 · Kiro CLI](https://kiro.dev/docs/cli/acp/)**。[`pkgs.kiro-cli`](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/ki/kiro-cli) 3.10.2。已有 x86_64-linux 主程序，对应渠道合并。
  - AUR [`kiro-cli`](https://aur.archlinux.org/packages/kiro-cli)
- [x] **[T106 · 复用 · MiniMax Code](https://agent.minimax.io)**。[`llm-agents#minimax-code`](https://github.com/numtide/llm-agents.nix/tree/main/packages/minimax-code) 0.8.8。Linux 索引已收录同源主程序。
  - AUR [`minimax-code`](https://aur.archlinux.org/packages/minimax-code)、[`minimax-code-bin`](https://aur.archlinux.org/packages/minimax-code-bin)
- [x] **[T107 · 无包 · Minion Code](https://github.com/femto/minion-code)**。AUR 未确认匹配项。
- [x] **[T108 · 复用 · Mistral Vibe](https://github.com/mistralai/mistral-vibe)**。[`pkgs.mistral-vibe`](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/mi/mistral-vibe) 3.2.2。已有 x86_64-linux 主程序，对应渠道合并。
  - AUR [`mistral-vibe`](https://aur.archlinux.org/packages/mistral-vibe)、[`mistral-vibe-bin`](https://aur.archlinux.org/packages/mistral-vibe-bin)
- [x] **[T109 · 无包 · Nova](https://www.compassap.ai/portfolio/nova.html)**。AUR 未确认匹配项。
- [x] **[T110 · 无包 · Poolside](https://docs.poolside.ai/cli/pool)**。AUR 未匹配，已有 `llm-agents#pool`。 [配方依据](https://github.com/numtide/llm-agents.nix/tree/main/packages/pool)
- [x] **[T111 · 复用 · Qoder](https://qoder.com)**。[`llm-agents#qoder-cli`](https://github.com/numtide/llm-agents.nix/tree/main/packages/qoder-cli) 1.1.113。国内版另有 qoder-cli-cn，IDE 见 T137。
  - AUR [`qoder-cli`](https://aur.archlinux.org/packages/qoder-cli)、[`qodercli-bin`](https://aur.archlinux.org/packages/qodercli-bin)、[`qoder-cli-cn-bin`](https://aur.archlinux.org/packages/qoder-cli-cn-bin)
- [x] **[T112 · 复用 · Qwen Code](https://qwenlm.github.io/qwen-code-docs/en/users/overview)**。[`pkgs.qwen-code`](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/qw/qwen-code) 0.29.6。已有 x86_64-linux 主程序，对应渠道合并。
  - AUR [`qwen-code-bin`](https://aur.archlinux.org/packages/qwen-code-bin)
- [x] **[T113 · 无包 · siGit Code](https://github.com/getsigit/sigit)**。AUR 未确认匹配项。
- [x] **[T114 · 新增 · Stakpak](https://stakpak.dev/) · P2**。[`stakpak`](../pkgs/stakpak/default.nix) 0.3.88。两个 AUR 名称都指向 [stakpak/agent](https://github.com/stakpak/agent) 同一制品，合并为一个命令和属性。
  - AUR [`stakpak-bin`](https://aur.archlinux.org/packages/stakpak-bin)、[`agent-tui-bin`](https://aur.archlinux.org/packages/agent-tui-bin)
- [x] **[T115 · 无包 · TRAE CLI](https://docs.trae.cn/cli_get-started-with-trae-cli)**。AUR 未确认匹配项。国内和国际 IDE 不等价于 CLI。
- [x] **[T116 · 新增 · VT Code](https://github.com/vinhnx/VTCode/blob/main/docs/guides/zed-acp.md)**。[`vtcode`](../pkgs/vtcode/default.nix) 0.191.1。现有 flake 的 [vtcode-src 锁](https://github.com/LiGoldragon/Mentci-AI/blob/HEAD/flake.lock) 停在 3 月 5 日的 main 快照。改用无 v 前缀的稳定 musl CLI 和手册，AUR 为 0.169.5。 [配方依据](https://github.com/LiGoldragon/Mentci-AI/blob/HEAD/Components/nix/vtcode.nix)
  - AUR [`vtcode-bin`](https://aur.archlinux.org/packages/vtcode-bin)

## 07 · 优化版、适配器和配套桌面

- [x] **[T117 · 复用 · Codex ACP](https://github.com/agentclientprotocol/codex-acp)**。[`pkgs.codex-acp`](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/co/codex-acp) 2.9.0。独立于 codex 主命令的 ACP 桥。
  - AUR [`codex-acp`](https://aur.archlinux.org/packages/codex-acp)
- [x] **[T118 · 复用 · Claude Agent ACP](https://github.com/agentclientprotocol/claude-agent-acp)**。[`llm-agents#claude-agent-acp`](https://github.com/numtide/llm-agents.nix/tree/main/packages/claude-agent-acp) 0.117.1。Linux 索引已收录同源主程序。
  - AUR [`claude-agent-acp`](https://aur.archlinux.org/packages/claude-agent-acp)、[`claude-agent-acp-bin`](https://aur.archlinux.org/packages/claude-agent-acp-bin)
- [x] **[T119 · 复用 · Amp ACP](https://github.com/tao12345666333/amp-acp)**。有 x86_64-linux 的 0.13.0 配方。检出链接仓库后用 `import ./nix/modules/packages/amp-acp.nix { inherit pkgs; }`，保留旁边的 amp.nix。[Nixpkgs PR #584499](https://github.com/NixOS/nixpkgs/pull/584499) 尚在审。 [配方依据](https://github.com/zekzekus/dotfiles/blob/HEAD/nix/modules/packages/amp-acp.nix)
  - AUR [`amp-acp-bin`](https://aur.archlinux.org/packages/amp-acp-bin)
- [x] **[T120 · 复用 · Antigravity ACP](https://antigravity.google/docs/ide/extensions/acp)**。[pkgs.antigravity-acp](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/an/antigravity-acp) 1.4.1 已提供独立 agy_acp_server 和 localharness_external。无需根据 agy 的名称推断。
  - AUR [`antigravity-acp-bin`](https://aur.archlinux.org/packages/antigravity-acp-bin)
- [x] **[T121 · 复用 · Oh My Pi · Bun](https://omp.sh/)**。`pkgs.omp` 19.5.1 以 nixpkgs 的 Bun 安装锁定依赖、构建 JS 并启动，另编译本机 Rust 扩展。已覆盖系统 Bun 运行方式。 [配方依据](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/om/omp)
  - AUR [`omp-bun`](https://aur.archlinux.org/packages/omp-bun)
- [ ] **[T122 · 待核 · Oh My Pi · 语法包](https://github.com/stencil-hq/wasm-grammars)**。AUR 按 v1 清单逐项获取 WASM 语法与授权文件。omp 的配方和 bun.lock 未显式固定这份清单，仍需核对资源查找路径、内置覆盖及各语法授权。
  - AUR [`oh-my-pi-grammars-bin`](https://aur.archlinux.org/packages/oh-my-pi-grammars-bin)
- [x] **[T123 · 复用 · Oh My Pi · zomp](https://github.com/rotkonetworks/zomp)**。[上游 flake](https://github.com/rotkonetworks/zomp/blob/HEAD/flake.nix) 导出 `github:rotkonetworks/zomp#omp`，提供独立模块。命令同名，避免和标准 omp 放在同一 profile。
  - AUR [`zomp-git`](https://aur.archlinux.org/packages/zomp-git)
- [ ] **[T124 · 待核 · Pi 的 Rust 移植](https://github.com/Dicklesworthstone/pi_agent_rust)**。已有 [pi-agent-rust 配方](https://github.com/DivitMittal/ai-nixCfg/blob/HEAD/pkgs/custom/pi-agent-rust/package.nix) 和 [piRust 输出](https://github.com/LiGoldragon/Mentci-AI/blob/HEAD/flake.nix)。v0.9.0 附额外许可条款且命令为 pi，不能按标准 MIT 和原版兼容处理。
  - AUR [`pi-agent-rust`](https://aur.archlinux.org/packages/pi-agent-rust)
- [x] **[T125 · 暂缓 · Factory Droid 定制版](https://github.com/rNoz/factory-ai-droid-cli-rnoz)**。[rNoz 1.8.0-1](https://github.com/rNoz/factory-ai-droid-cli-rnoz/releases/tag/v1.8.0-1) 调整了标题和按键，受专有客户端的许可和补丁适用版本约束。Numtide 的 `droid` 已到 1.34.0。 [配方依据](https://github.com/numtide/llm-agents.nix/tree/main/packages/droid)
  - AUR [`factory-ai-droid-cli-rnoz-bin`](https://aur.archlinux.org/packages/factory-ai-droid-cli-rnoz-bin)
- [x] **[T126 · 暂缓 · MiniMax 加固版](https://agent.minimax.io/)**。PKGBUILD 打包的是第三方 Electron GUI、启动脚本和 AppArmor 配置，并要求 SUID 沙箱。没有可直接等价移植的 MiniMax CLI 优化。
  - AUR [`minimax-bin-hardened`](https://aur.archlinux.org/packages/minimax-bin-hardened)
- [x] **[T127 · 暂缓 · Codex Locality](https://github.com/sssemil/codex-locality-bin)**。改动为可选 --local-sessions，实际仍安装 codex。仅找到基于主线快照的 0.r1 发行，未确认跟进当前 Codex 的补丁，避免替换标准命令。
  - AUR [`codex-locality-bin`](https://aur.archlinux.org/packages/codex-locality-bin)
- [x] **[T128 · 暂缓 · Codex 第三方补丁](https://github.com/openai/codex)**。[预编译仓库](https://github.com/OneNoted/openai-codex-reasoning-bin) 已归档，停在 0.153.4。源码渠道跟踪 0.177.4，仍与 `codex` 等标准命令冲突，暂不接管私有补丁。
  - AUR [`openai-codex-reasoning`](https://aur.archlinux.org/packages/openai-codex-reasoning)、[`openai-codex-reasoning-bin`](https://aur.archlinux.org/packages/openai-codex-reasoning-bin)
- [ ] **[T129 · 待核 · Claude Code Rust 移植](https://github.com/srothgan/claude-code-rust)**。独立 Rust 实现已到 0.17.0，[Nixpkgs PR #577499](https://github.com/NixOS/nixpkgs/pull/577499) 正在引入 0.16.1，等待上游审查，不将其视作官方 CLI。
  - AUR [`claude-code-rust-bin`](https://aur.archlinux.org/packages/claude-code-rust-bin)
- [x] **[T130 · 复用 · ChatGPT Linux 桌面](https://chatgpt.com/download)**。[`llm-agents#chatgpt`](https://github.com/numtide/llm-agents.nix/tree/main/packages/chatgpt) 26.1212.32238。Linux 索引已收录同源主程序。
  - AUR [`chatgpt-desktop`](https://aur.archlinux.org/packages/chatgpt-desktop)
- [x] **[T131 · 复用 · Codex 桌面与社区移植](https://openai.com/codex)**。[ilysenko 上游 flake](https://github.com/ilysenko/codex-desktop-linux/blob/HEAD/flake.nix) 可用 `nix run github:ilysenko/codex-desktop-linux`。[NUR](https://github.com/lihaoze123/nur-packages/tree/HEAD/pkgs/codex-desktop) 另有 `pkgs.nur.repos.lihaoze123.codex-desktop`。旧打包脚本、社区重打包和 beta 仅记渠道。
  - AUR [`codex-desktop-bin`](https://aur.archlinux.org/packages/codex-desktop-bin)、[`codex-desktop-git`](https://aur.archlinux.org/packages/codex-desktop-git)、[`codex-desktop-linux`](https://aur.archlinux.org/packages/codex-desktop-linux)、[`codex-app-bin`](https://aur.archlinux.org/packages/codex-app-bin)、[`codex-app-beta-unofficial`](https://aur.archlinux.org/packages/codex-app-beta-unofficial)、[`codex-app-unofficial`](https://aur.archlinux.org/packages/codex-app-unofficial)、[`codex-app-electron-port-bin`](https://aur.archlinux.org/packages/codex-app-electron-port-bin)
- [x] **[T132 · 暂缓 · Codex Native GTK](https://github.com/Redminote11tech/Codex-Native)**。GTK 客户端有独立价值，但仓库已归档，最后 Linux 包为 r146.8f36d66，未见后续维护。
  - AUR [`codex-native-bin`](https://aur.archlinux.org/packages/codex-native-bin)、[`codex-native-git`](https://aur.archlinux.org/packages/codex-native-git)
- [x] **[T133 · 复用 · Claude Desktop Linux](https://claude.com/download)**。[`llm-agents#claude-desktop`](https://github.com/numtide/llm-agents.nix/tree/main/packages/claude-desktop) 19.9903.1。Linux 索引已收录同源主程序。
  - AUR [`claude-desktop`](https://aur.archlinux.org/packages/claude-desktop)、[`ya-claude`](https://aur.archlinux.org/packages/ya-claude)
- [x] **[T134 · 复用 · Claude 桌面壳及定制版](https://github.com/patrickjaja/claude-desktop-extra)**。[Extra 的上游 flake](https://github.com/patrickjaja/claude-desktop-extra/blob/HEAD/flake.nix) 有 `github:patrickjaja/claude-desktop-extra#claude-desktop-extra`。Aegix 未见稳定发行，Tauri 分支停在 2025 年，均不扩大分发。
  - AUR [`claude-desktop-extra`](https://aur.archlinux.org/packages/claude-desktop-extra)、[`claude-desktop-aegix-bin`](https://aur.archlinux.org/packages/claude-desktop-aegix-bin)、[`claude-tauri-desktop-git`](https://aur.archlinux.org/packages/claude-tauri-desktop-git)
- [x] **[T135 · 复用 · Claude Cage](https://github.com/Lee-xeo/Claude-Cage)**。[`claude-cage`](../pkgs/claude-cage/default.nix) 0.2.5。已有桌面包。
  - AUR [`claude-cage-bin`](https://aur.archlinux.org/packages/claude-cage-bin)、[`claude-cage-git`](https://aur.archlinux.org/packages/claude-cage-git)
- [x] **[T136 · 复用 · OpenCode 桌面](https://opencode.ai)**。[`llm-agents#opencode-desktop`](https://github.com/numtide/llm-agents.nix/tree/main/packages/opencode-desktop) 1.19.6。历史版及独立启动器仅作对照。
  - AUR [`opencode-desktop-bin`](https://aur.archlinux.org/packages/opencode-desktop-bin)、[`opencode-desktop-git`](https://aur.archlinux.org/packages/opencode-desktop-git)、[`opencode-desktop-git-bin`](https://aur.archlinux.org/packages/opencode-desktop-git-bin)、[`opencode-desktop-launcher`](https://aur.archlinux.org/packages/opencode-desktop-launcher)、[`opencode-desktop-v1-bin`](https://aur.archlinux.org/packages/opencode-desktop-v1-bin)
- [x] **[T137 · 复用 · Qoder 与 Qoder CN 桌面](https://qoder.com/download)**。[`qoder-cn`](../pkgs/qoder-cn/default.nix) 0.6.9。国际版另有 [`qoder`](../pkgs/qoder/default.nix)，不按镜像建包。
  - AUR [`qoder`](https://aur.archlinux.org/packages/qoder)、[`qoder-agent`](https://aur.archlinux.org/packages/qoder-agent)、[`qoder-bin`](https://aur.archlinux.org/packages/qoder-bin)、[`qoder-cn`](https://aur.archlinux.org/packages/qoder-cn)、[`qoder-cn-agent`](https://aur.archlinux.org/packages/qoder-cn-agent)、[`qoder-cn-bin`](https://aur.archlinux.org/packages/qoder-cn-bin)、[`qoder-cn-ide`](https://aur.archlinux.org/packages/qoder-cn-ide)、[`qoder-cn-ide-bin`](https://aur.archlinux.org/packages/qoder-cn-ide-bin)、[`qoder-gui-bin`](https://aur.archlinux.org/packages/qoder-gui-bin)、[`qoder-ide`](https://aur.archlinux.org/packages/qoder-ide)、[`qoder-ide-bin`](https://aur.archlinux.org/packages/qoder-ide-bin)
- [x] **[T138 · 复用 · TRAE 国内及国际 IDE](https://www.trae.cn/)**。国内用本仓库 `trae-cn`，国际版用 [nur.repos.lonerOrz.trae](https://github.com/nix-community/nur-combined/tree/main/repos/lonerOrz/pkgs/trae) 3.6.24。另见 [国内 PR](https://github.com/NixOS/nixpkgs/pull/509065) 和 [国际 PR](https://github.com/NixOS/nixpkgs/pull/507709)，不逐镜像建属性。 [配方依据](https://github.com/JimmyWang0417/nur-packages/tree/main/pkgs/trae-cn)
  - AUR [`trae`](https://aur.archlinux.org/packages/trae)、[`trae-bin`](https://aur.archlinux.org/packages/trae-bin)、[`trae-cn`](https://aur.archlinux.org/packages/trae-cn)、[`trae-cn-bin`](https://aur.archlinux.org/packages/trae-cn-bin)、[`trae-cn-desktop-bin`](https://aur.archlinux.org/packages/trae-cn-desktop-bin)、[`trae-cn-ide`](https://aur.archlinux.org/packages/trae-cn-ide)、[`trae-ide`](https://aur.archlinux.org/packages/trae-ide)、[`trae-sg`](https://aur.archlinux.org/packages/trae-sg)、[`trae-us`](https://aur.archlinux.org/packages/trae-us)
- [x] **[T139 · 复用 · Antigravity 桌面及 IDE](https://antigravity.google/product/antigravity-2)**。[pkgs.antigravity-hub](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/an/antigravity-hub) 2.38.0 与 [pkgs.antigravity-ide](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/an/antigravity-ide) 2.9.0 分别覆盖桌面与 IDE，排除非官方镜像。
  - AUR [`antigravity`](https://aur.archlinux.org/packages/antigravity)、[`antigravity-appimage`](https://aur.archlinux.org/packages/antigravity-appimage)、[`antigravity-bin`](https://aur.archlinux.org/packages/antigravity-bin)、[`antigravity-ide`](https://aur.archlinux.org/packages/antigravity-ide)、[`antigravity-ide-bin`](https://aur.archlinux.org/packages/antigravity-ide-bin)、[`antigravity-latest-bin`](https://aur.archlinux.org/packages/antigravity-latest-bin)
- [x] **[T140 · 复用 · Cursor IDE](https://www.cursor.com)**。[`pkgs.code-cursor`](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/co/code-cursor) 3.27.22。使用稳定桌面，early-access 和 nightly 不另建属性。
  - AUR [`cursor-appimage`](https://aur.archlinux.org/packages/cursor-appimage)、[`cursor-bin`](https://aur.archlinux.org/packages/cursor-bin)、[`cursor-early-access-bin`](https://aur.archlinux.org/packages/cursor-early-access-bin)、[`cursor-nightly-bin`](https://aur.archlinux.org/packages/cursor-nightly-bin)
- [x] **[T141 · 复用 · Amp 桌面](https://ampcode.com)**。[`llm-agents#amp-desktop`](https://github.com/numtide/llm-agents.nix/tree/main/packages/amp-desktop) 0.1.29955361。x86_64 与 aarch64 Linux 均有独立的桌面入口。
  - AUR [`amp-desktop-bin`](https://aur.archlinux.org/packages/amp-desktop-bin)
- [x] **[T142 · 暂缓 · Cline 桌面](https://cline.bot/desktop)**。[0.0.51](https://github.com/cline/cline/releases/tag/desktop-v0.0.51) 提供两种架构的签名 deb。Nixpkgs cline 是 CLI。两条 AUR 渠道合并，桌面独立列为后续候选。
  - AUR [`cline-desktop`](https://aur.archlinux.org/packages/cline-desktop)、[`cline-desktop-bin`](https://aur.archlinux.org/packages/cline-desktop-bin)
- [x] **[T143 · 暂缓 · CodeBuddy IDE](https://github.com/JipZeonGit/codebuddy-ide-cn-linux)**。国内版 4.12.0.37847260 使用腾讯专有 x64 deb，地址含额外构建号和哈希。WorkBuddy 与 codebuddy-code 均不覆盖该 IDE，尚缺可验证的更新源。
  - AUR [`codebuddy-ide-cn`](https://aur.archlinux.org/packages/codebuddy-ide-cn)
- [x] **[T144 · 复用 · Devin 桌面](https://devin.ai/desktop)**。[`pkgs.devin-desktop`](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/de/devin-desktop) 3.16.16。采用 x86_64 Linux 稳定桌面，Next 渠道不另设属性。
  - AUR [`devin-desktop`](https://aur.archlinux.org/packages/devin-desktop)、[`devin-desktop-next`](https://aur.archlinux.org/packages/devin-desktop-next)
- [x] **[T145 · 复用 · GitHub Copilot 应用](https://github.com/github/app)**。[`pkgs.github-copilot-app`](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/gi/github-copilot-app) 1.1.32。已有官方 deb 的 Linux x64 和 ARM64 配方。合并三个 AUR 渠道，后续升级优先回馈 Nixpkgs。
  - AUR [`github-copilot-app-appimage`](https://aur.archlinux.org/packages/github-copilot-app-appimage)、[`github-copilot-app-bin`](https://aur.archlinux.org/packages/github-copilot-app-bin)、[`github-copilot-bin`](https://aur.archlinux.org/packages/github-copilot-bin)
- [x] **[T146 · 复用 · goose 桌面](https://github.com/aaif-goose/goose)**。[`pkgs.goose-desktop`](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/go/goose-desktop) 1.60.2。桌面端从源码构建，使用 goose-cli 对应版本，合并源码和预编译两种入口。
  - AUR [`goose-desktop`](https://aur.archlinux.org/packages/goose-desktop)、[`goose-desktop-bin`](https://aur.archlinux.org/packages/goose-desktop-bin)
- [x] **[T147 · 复用 · Grok Build 编辑器](https://docs.x.ai/build/overview)**。[andreaugustoaragao 的桌面配方](https://github.com/andreaugustoaragao/nix/blob/HEAD/pkgs/grok-build-desktop.nix) 3.34.14 支持 Linux x64 和 ARM64。检出后用 `pkgs.callPackage ./pkgs/grok-build-desktop.nix {}`。Nixpkgs grok-build 只覆盖 CLI。
  - AUR [`spacex-grok-build`](https://aur.archlinux.org/packages/spacex-grok-build)
- [x] **[T148 · 复用 · Grok Bot 桌面](https://x.ai/bot)**。[`llm-agents#grok-bot`](https://github.com/numtide/llm-agents.nix/tree/main/packages/grok-bot) 1.11.3。覆盖 Linux x64 和 ARM64 桌面。合并五个 AUR 渠道，不依据包名另拆 unmodified 版。
  - AUR [`grok-bot`](https://aur.archlinux.org/packages/grok-bot)、[`grok-bot-bin`](https://aur.archlinux.org/packages/grok-bot-bin)、[`grok-bot-desktop-bin`](https://aur.archlinux.org/packages/grok-bot-desktop-bin)、[`grok-bot-unmodified`](https://aur.archlinux.org/packages/grok-bot-unmodified)、[`spacex-grok-bot`](https://aur.archlinux.org/packages/spacex-grok-bot)
- [x] **[T149 · 复用 · Hermes 桌面](https://github.com/NousResearch/hermes-agent)**。[`llm-agents#hermes-desktop`](https://github.com/numtide/llm-agents.nix/tree/main/packages/hermes-desktop) 1.0.3。覆盖两种 Linux 架构。桌面与命令行分开引用。
  - AUR [`hermes-agent-desktop`](https://aur.archlinux.org/packages/hermes-agent-desktop)、[`hermes-agent-desktop-bin`](https://aur.archlinux.org/packages/hermes-agent-desktop-bin)
- [x] **[T150 · 暂缓 · Kilo Code 桌面](https://kilo.ai)**。[kilo-desktop-bin](https://aur.archlinux.org/cgit/aur.git/plain/PKGBUILD?h=kilo-desktop-bin) 对应 Anaconda Kilo Desktop 1.0.2.20261211。只找到随 latest 变化的两种架构 deb，无法保证重建旧版本。KiloCode 的 TUI 另计。
  - AUR [`kilo-desktop-bin`](https://aur.archlinux.org/packages/kilo-desktop-bin)
- [x] **[T151 · 复用 · Kimi Code 桌面](https://kimi.com/code)**。[AzurIce 的 flake](https://github.com/AzurIce/flakes/blob/HEAD/packages/kimi-code-desktop.nix) 导出 `github:AzurIce/flakes#kimi-code-desktop` 1.7.0，解包官方 Linux x64 AppImage。区域 API 固定版和社区 ARM 移植仍需单独验证。[Nixpkgs PR #599032](https://github.com/NixOS/nixpkgs/pull/599032) 尚未合并。
  - AUR [`kimi-code-desktop-bin`](https://aur.archlinux.org/packages/kimi-code-desktop-bin)、[`kimi-code-cn-bin`](https://aur.archlinux.org/packages/kimi-code-cn-bin)、[`kimi-code-intl-bin`](https://aur.archlinux.org/packages/kimi-code-intl-bin)
- [x] **[T152 · 复用 · Kiro 桌面](https://kiro.dev/)**。[`pkgs.kiro`](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/ki/kiro) 1.6.42。覆盖 Linux x64 IDE。Kiro Crew 可单独使用 [MatthewWinnan 的 kirocrew-desktop](https://github.com/MatthewWinnan/nixos-configs/blob/HEAD/derivations/kirocrew-desktop/default.nix)，两种架构均有更新脚本，0.13.0 落后于[上游 0.15.0](https://github.com/kirodotdev/KiroCrew/releases/tag/v0.15.0)。
  - AUR [`kiro-ide`](https://aur.archlinux.org/packages/kiro-ide)、[`kiro-crew-bin`](https://aur.archlinux.org/packages/kiro-crew-bin)
- [x] **[T153 · 暂缓 · MiniMax Code 桌面](https://code.minimax.cn/)**。[3.1.26](https://aur.archlinux.org/cgit/aur.git/plain/PKGBUILD?h=minimax-code-desktop) 从 macOS 重打，区域版 3.1.24 使用同一 Windows 程序。尚缺可直接复用的 Linux 发行物，需先核对 Electron、原生扩展及移植许可。
  - AUR [`minimax-code-desktop`](https://aur.archlinux.org/packages/minimax-code-desktop)、[`minimax-code-cn-bin`](https://aur.archlinux.org/packages/minimax-code-cn-bin)、[`minimax-code-intl-bin`](https://aur.archlinux.org/packages/minimax-code-intl-bin)
- [x] **[T154 · 复用 · Mistral Vibe 桌面](https://mistral.ai/products/vibe/)**。[Jylhis 的 vibe-desktop](https://github.com/Jylhis/nixpkgs-extra/blob/HEAD/packages/vibe-desktop/package.nix) 1.9.0 封装官方 x64 deb，12 月已修复钥匙串与托盘。更新源有访问限制，目前手动跟版。
  - AUR [`mistral-vibe-desktop-bin`](https://aur.archlinux.org/packages/mistral-vibe-desktop-bin)
- [x] **[T155 · 暂缓 · Pi 社区桌面](https://github.com/abcwyc/pi-agent-desktop)**。[0.9.4](https://github.com/abcwyc/pi-agent-desktop/releases/tag/v0.9.4) 提供签名 amd64 deb。此社区会话 GUI 独立于 Pi CLI，后续需验证宿主集成和数据目录兼容。
  - AUR [`pi-agent-desktop-bin`](https://aur.archlinux.org/packages/pi-agent-desktop-bin)

## 08 · 其他工作区、调度和配套工具

- [x] **[T156 · 暂缓 · AWS CLI Agent Orchestrator](https://github.com/awslabs/cli-agent-orchestrator) · P2**。[v2.6.0](https://github.com/awslabs/cli-agent-orchestrator/blob/v2.6.0/pyproject.toml) 要求 Python ≥3.11、tmux ≥3.3、libtmux ≥0.51 且 <0.67.2。锁内 libtmux 0.61.0 合适，但 cryptography 48.0.0 和 dnspython 2.8.0 低于 50.0.0 与 2.9.2。[PyPI](https://pypi.org/project/cli-agent-orchestrator/) 当次 Linux wheel 为 2.5.5，解包确认有 cao-tui、web_ui、ext_apps/static，不能替代 2.6.0 的 Rust TUI、web 和 cao_mcp_apps 构建。[现有模块](https://github.com/docker-x/devenv/blob/HEAD/modules/agents/cao.nix) 运行时 uv tool install，[另一处](https://github.com/impure0xntk/home-manager-base/blob/HEAD/modules/ai/orchestration/default.nix) 为注释。暂不降低依赖下限或维护独立 Python 闭包。
  - AUR [`cli-agent-orchestrator`](https://aur.archlinux.org/packages/cli-agent-orchestrator)
- [x] **[T157 · 复用 · Agent of Empires](https://github.com/agent-of-empires/agent-of-empires)**。[`github:agent-of-empires/agent-of-empires#default`](https://github.com/agent-of-empires/agent-of-empires/blob/main/flake.nix)。需要 Web 界面时可选 aoe-with-web。
  - AUR [`agent-of-empires-bin`](https://aur.archlinux.org/packages/agent-of-empires-bin)
- [x] **[T158 · 复用 · Agent Deck](https://github.com/asheshgoplani/agent-deck)**。[`llm-agents#agent-deck`](https://github.com/numtide/llm-agents.nix/tree/main/packages/agent-deck) 1.16.45。Linux 索引已收录同源主程序。
  - AUR [`agent-deck`](https://aur.archlinux.org/packages/agent-deck)、[`agent-deck-bin`](https://aur.archlinux.org/packages/agent-deck-bin)
- [x] **[T159 · 复用 · OpenChamber](https://github.com/btriapitsyn/openchamber)**。[`llm-agents#openchamber`](https://github.com/numtide/llm-agents.nix/tree/main/packages/openchamber) 2.10.0。覆盖主程序，独立桌面渠道仍需单独核实。
  - AUR [`openchamber`](https://aur.archlinux.org/packages/openchamber)、[`openchamber-arch-bin`](https://aur.archlinux.org/packages/openchamber-arch-bin)、[`openchamber-bin`](https://aur.archlinux.org/packages/openchamber-bin)、[`openchamber-desktop`](https://aur.archlinux.org/packages/openchamber-desktop)、[`openchamber-desktop-appimage`](https://aur.archlinux.org/packages/openchamber-desktop-appimage)、[`openchamber-desktop-bin`](https://aur.archlinux.org/packages/openchamber-desktop-bin)、[`openchamber-desktop-git`](https://aur.archlinux.org/packages/openchamber-desktop-git)
- [x] **[T160 · 复用 · Superset Agent IDE](https://superset.sh)**。现有 2.0.16 配方从 superset-sh 的 desktop 标签取 x86_64 AppImage。检出后用 `pkgs.callPackage ./by-name/superset/desktop.nix {}`，命令 superset-desktop，排除 Apache 产品。 [配方依据](https://github.com/viicslen-nix/packages/blob/main/by-name/superset/desktop.nix)
  - AUR [`superset-bin`](https://aur.archlinux.org/packages/superset-bin)、[`superset-desktop-bin`](https://aur.archlinux.org/packages/superset-desktop-bin)
- [x] **[T161 · 复用 · Vibe Kanban](https://vibekanban.com)**。现有配方与 AUR 同为 0.1.44，含前端和 Rust 应用。检出后用 `pkgs.callPackage ./pkgs/vibe-kanban {}`。 [配方依据](https://github.com/ekala-project/ekapkgs/blob/master/pkgs/vibe-kanban/default.nix)
  - AUR [`vibe-kanban-bin`](https://aur.archlinux.org/packages/vibe-kanban-bin)
- [x] **[T162 · 复用 · Claude Code UI / CloudCLI](https://github.com/siteboon/claudecodeui)**。现有 CloudCLI 1.37.13 与 siteboon 上游一致，检出后用 `pkgs.callPackage ./pkgs/cloudcli {}`。不引入旧 npm 包。 [配方依据](https://github.com/amadejkastelic/infra/blob/main/pkgs/cloudcli/default.nix)
  - AUR [`claudecodeui`](https://aur.archlinux.org/packages/claudecodeui)、[`claude-code-ui`](https://aur.archlinux.org/packages/claude-code-ui)
- [x] **[T163 · 复用 · CodexMonitor](https://github.com/tomdavenport/CodexMonitor)**。tomdavenport 是 Dimillian 的旧 fork，未发稳定包。主项目 `github:Dimillian/CodexMonitor#default` 已导出 Tauri 应用。 [配方依据](https://github.com/Dimillian/CodexMonitor/blob/main/flake.nix)
  - AUR [`codex-monitor-git`](https://aur.archlinux.org/packages/codex-monitor-git)
- [ ] **[T164 · 待核 · cmux 浏览器与 GTK 分支](https://cmux.com/linux)**。浏览器 nightly 与 [GTK 移植](https://github.com/douglas/cmux-gtk) 来源不同。后者 alpha 仅见 Linux 远端程序，GTK4 前端还需要 Ghostty 子模块，不能用远端程序代替。
  - AUR [`cmux-browser-nightly-bin`](https://aur.archlinux.org/packages/cmux-browser-nightly-bin)、[`cmux-gtk`](https://aur.archlinux.org/packages/cmux-gtk)
- [x] **[T165 · 无包 · cmux TUI · manaflow-ai](https://github.com/manaflow-ai/cmux)**。同名 AUR 包为串口工具。manaflow-ai 版可查第三方包的 cmux-tui 0.9.9。 [配方依据](https://github.com/deepwatrcreatur/nix-cmux-tui/blob/main/package.nix)
- [x] **[T166 · 复用 · CC Switch](https://github.com/farion1231/cc-switch)**。[`cc-switch`](../pkgs/cc-switch/default.nix) 4.0.40。已有桌面包，CLI 另列。
  - AUR [`cc-switch`](https://aur.archlinux.org/packages/cc-switch)、[`cc-switch-bin`](https://aur.archlinux.org/packages/cc-switch-bin)
- [x] **[T167 · 复用 · CC Switch CLI](https://github.com/SaladDay/cc-switch-cli)**。[`llm-agents#cc-switch-cli`](https://github.com/numtide/llm-agents.nix/tree/main/packages/cc-switch-cli) 5.13.0。Linux 索引已收录同源主程序。
  - AUR [`cc-switch-cli`](https://aur.archlinux.org/packages/cc-switch-cli)、[`cc-switch-cli-bin`](https://aur.archlinux.org/packages/cc-switch-cli-bin)、[`cc-switch-cli-git`](https://aur.archlinux.org/packages/cc-switch-cli-git)、[`cc-switch-cli-musl-bin`](https://aur.archlinux.org/packages/cc-switch-cli-musl-bin)
- [x] **[T168 · 新增 · Token Monitor](https://github.com/Javis603/token-monitor)**。[`token-monitor`](../pkgs/token-monitor/default.nix) 0.109.0。[个人配置](https://github.com/JimmyWang0417/nixos-config/blob/HEAD/packages/token-monitor/default.nix) 内的 0.102.1 未作为独立公共包维护。提取应用并复用 nixpkgs Electron，个人配置保持原样。
  - AUR [`token-monitor-bin`](https://aur.archlinux.org/packages/token-monitor-bin)
- [x] **[T169 · 暂缓 · Token Monitor TUI](https://github.com/xzy9565/token-monitor)**。[0.2.21](https://github.com/xzy9565/token-monitor/releases/tag/v0.2.21) 有 Linux x86_64 归档。这是独立的 Rust 终端配额调度工具，命令与 T168 冲突，且要单独管理账号凭据。暂缓到能验证命令隔离和凭据迁移。
  - AUR [`token-monitor-tui-bin`](https://aur.archlinux.org/packages/token-monitor-tui-bin)
- [x] **[T170 · 复用 · ZCode 桌面与命令行](https://zcode.z.ai/)**。[Numtide zcode](https://github.com/numtide/llm-agents.nix/tree/main/packages/zcode) 4.2.0 和 [nur.repos.zhyiheihei.zcode](https://github.com/nix-community/nur-combined/tree/main/repos/zhyiheihei/pkgs/uncategorized/zcode) 4.2.1 可复用。社区补丁、地区渠道及 CLI 未证明等价，不用它们替换官方包。
  - AUR [`z-code`](https://aur.archlinux.org/packages/z-code)、[`z-code-bin`](https://aur.archlinux.org/packages/z-code-bin)、[`zcode`](https://aur.archlinux.org/packages/zcode)、[`zcode-bin`](https://aur.archlinux.org/packages/zcode-bin)、[`zcode-ce-bin`](https://aur.archlinux.org/packages/zcode-ce-bin)、[`zcode-cli`](https://aur.archlinux.org/packages/zcode-cli)、[`zcode-cn-bin`](https://aur.archlinux.org/packages/zcode-cn-bin)、[`zcode-intl-bin`](https://aur.archlinux.org/packages/zcode-intl-bin)、[`zcode-open`](https://aur.archlinux.org/packages/zcode-open)、[`zcode-pro`](https://aur.archlinux.org/packages/zcode-pro)、[`zcode-redminote11tech`](https://aur.archlinux.org/packages/zcode-redminote11tech)、[`zcode-zai-cn-bin`](https://aur.archlinux.org/packages/zcode-zai-cn-bin)

## 09 · 延伸对标，未授权批量新增

- [x] **[T171 · 暂缓 · CrewBeacon · Plasma 与 Paseo](https://github.com/Conqrex/Conqrex.CrewBeacon)**。[0.1.4](https://github.com/Conqrex/Conqrex.CrewBeacon/blob/v0.1.4/package/metadata.json) 是 Plasma 6 小部件。上游脚本将内容写入个人目录，需改用标准 plasmoid 布局并核对 QML 对 Paseo 的调用。
  - AUR [`crewbeacon`](https://aur.archlinux.org/packages/crewbeacon)
- [x] **[T172 · 暂缓 · Aizen](https://github.com/talmetis-labs/aizen)**。[0.7.14](https://github.com/talmetis-labs/aizen/releases/tag/v0.7.14) 提供 Linux x64、SHA-256 和源码锁。安装器默认写入 ~/.aizen/bin，后续评估 Rust 源码构建和独立 serve 测试。
  - AUR [`aizen-bin`](https://aur.archlinux.org/packages/aizen-bin)
- [x] **[T173 · 暂缓 · 1Code](https://github.com/21st-dev/1code)**。上游已归档，[0.0.84](https://github.com/21st-dev/1code/releases/tag/v0.0.84) 没有发行资产。跳过需自行持续维护的 Electron 与 Bun 构建链。
  - AUR [`1code`](https://aur.archlinux.org/packages/1code)
- [x] **[T174 · 暂缓 · Agent Bridge](https://github.com/raysonmeng/agent-bridge)**。[0.1.31](https://github.com/raysonmeng/agent-bridge/blob/v0.1.31/package.json) 的 agentbridge 和 abg 依赖 Bun ≥ 1.3.11，[安装脚本](https://github.com/raysonmeng/agent-bridge/blob/v0.1.31/scripts/postinstall.cjs) 会探测外部 CLI 和初始化配置，需先隔离这些操作。
  - AUR [`agent-bridge`](https://aur.archlinux.org/packages/agent-bridge)
- [x] **[T175 · 暂缓 · Claude Code Bridge](https://github.com/bfly123/claude_code_bridge)**。项目迁至 [SeemSeam](https://github.com/SeemSeam/claude_codex_bridge/releases/tag/v8.7.26)。AUR 的 Python 5.2.9 与新 Linux 8.7.26 主包、侧栏和 @seemseam/ccb 分发不同，需重新核实安装布局与自更新。
  - AUR [`claude-code-bridge-git`](https://aur.archlinux.org/packages/claude-code-bridge-git)
- [x] **[T176 · 复用 · Claudette](https://github.com/utensils/Claudette)**。[上游 flake](https://github.com/utensils/claudette/blob/58c6976dd86115f462d61ef57223db1bc56a9db3/flake.nix#L279-L347) 导出 `github:utensils/claudette#claudette` 和 `#claudette-server`，支持 x64 与 ARM64 Linux。合并源码、二进制及 Git 渠道。
  - AUR [`claudette`](https://aur.archlinux.org/packages/claudette)、[`claudette-bin`](https://aur.archlinux.org/packages/claudette-bin)、[`claudette-git`](https://aur.archlinux.org/packages/claudette-git)
- [x] **[T177 · 暂缓 · CLI 微信桥](https://github.com/unlinearity/cli-wechat-bridge)**。[cli-wechat-bridge 和 cli-chat-bridge](https://github.com/unlinearity/cli-wechat-bridge/blob/main/package.json) 同步发版，微信、企微和 Telegram 共用 CLI。需要 Node ≥ 22.13，待验证 node-pty 离线构建与安装后权限脚本。
  - AUR [`cli-wechat-bridge`](https://aur.archlinux.org/packages/cli-wechat-bridge)
- [x] **[T178 · 暂缓 · Remodex](https://www.npmjs.com/package/remodex)**。[npm](https://registry.npmjs.org/remodex/latest) 已到 4.1.0 并改用 Apache-2.0，AUR 仍为 1.3.8。Linux 只支持[前台桥接](https://github.com/Emanuele-web04/remodex#readme)，后台重连依赖 launchd，安装器还引导安装 Codex CLI。
  - AUR [`remodex`](https://aur.archlinux.org/packages/remodex)
- [x] **[T179 · 暂缓 · Riffpad](https://github.com/riffpad/riffpad)**。[0.2.6](https://github.com/riffpad/riffpad/releases/tag/v0.2.6) 提供两种架构和 SHA-256。设备端为 Apache-2.0，[中继为 BSL 1.1](https://github.com/riffpad/riffpad#license)。后续仅考虑可独立运行的本地 daemon。
  - AUR [`riffpad-bin`](https://aur.archlinux.org/packages/riffpad-bin)
- [x] **[T180 · 暂缓 · V77 Remote](https://github.com/Vniverse77/v77-remote)**。[0.4.4](https://github.com/Vniverse77/v77-remote/releases/tag/v0.4.4) 分发独立 daemon 和桌面端。配对需要 Tailscale，setup 会创建持久 tmux 会话和 systemd 服务，暂未完成隔离验证。
  - AUR [`v77-remote-bin`](https://aur.archlinux.org/packages/v77-remote-bin)、[`v77-remote-desktop-bin`](https://aur.archlinux.org/packages/v77-remote-desktop-bin)
- [x] **[T181 · 暂缓 · Zedra](https://github.com/deltaqdev/zedra)**。[0.4.4](https://github.com/deltaqdev/zedra/releases/tag/v0.4.4) Linux 包只有手机远程编辑所需的主机端。上游标为实验性，暂未实测移动端扫码配对。
  - AUR [`zedra-bin`](https://aur.archlinux.org/packages/zedra-bin)
- [x] **[T182 · 暂缓 · Superharness](https://github.com/backmeupplz/superharness)**。两种渠道共用 tmux 和 Agent。[正式发行](https://github.com/backmeupplz/superharness/releases/latest)、crates 和 AUR 仍为 0.3.3，[0.4.0](https://github.com/backmeupplz/superharness/tree/v0.4.0) 只有源码标签，等稳定渠道同步后再评估。
  - AUR [`superharness`](https://aur.archlinux.org/packages/superharness)、[`superharness-bin`](https://aur.archlinux.org/packages/superharness-bin)
- [x] **[T183 · 暂缓 · Codenomad](https://github.com/NeuralNomadsAI/CodeNomad)**。[1.3.0](https://github.com/NeuralNomadsAI/CodeNomad/releases/tag/v1.3.0) 同时提供 Electron、Tauri、Rune 和 Server。AUR Tauri 停在 0.20.1，2.0 预览以 Rune 为主，保留 Tauri 分支独立评估。
  - AUR [`codenomad-bin`](https://aur.archlinux.org/packages/codenomad-bin)、[`codenomad-tauri-bin`](https://aur.archlinux.org/packages/codenomad-tauri-bin)
- [x] **[T184 · 复用 · Claude Squad](https://github.com/smtg-ai/claude-squad)**。[deepanchal](https://github.com/deepanchal/nixos/blob/HEAD/pkgs/claude-squad/default.nix) 与 [jerzyszyjut](https://github.com/jerzyszyjut/nixos-config/blob/HEAD/pkgs/claude-squad/default.nix) 都提供 1.0.20。检出后使用 `pkgs.callPackage ./pkgs/claude-squad {}`，命令为 `cs`。[Nixpkgs PR #424155](https://github.com/NixOS/nixpkgs/pull/424155) 尚未合并，NUR aster-void 的旧配方没有公开导出。
  - AUR [`claude-squad`](https://aur.archlinux.org/packages/claude-squad)、[`claude-squad-bin`](https://aur.archlinux.org/packages/claude-squad-bin)
- [x] **[T185 · 复用 · Ralph TUI](https://github.com/subsy/ralph-tui)**。[`llm-agents#ralph-tui`](https://github.com/numtide/llm-agents.nix/tree/main/packages/ralph-tui) 0.12.0。已提供同版本 x86_64 Linux 终端程序。
  - AUR [`ralph-tui`](https://aur.archlinux.org/packages/ralph-tui)
- [x] **[T186 · 暂缓 · Claude GUI](https://github.com/DonutsDelivery/simple-claude-gui)**。上游已更名为 [simple-code-gui 1.3.58](https://github.com/DonutsDelivery/simple-code-gui/releases/tag/v1.3.58)，AUR 二进制版过期。需评估 [PolyForm Noncommercial](https://github.com/DonutsDelivery/simple-code-gui/blob/HEAD/LICENSE) 限制和运行时自动安装依赖。
  - AUR [`simple-claude-gui`](https://aur.archlinux.org/packages/simple-claude-gui)、[`simple-claude-gui-bin`](https://aur.archlinux.org/packages/simple-claude-gui-bin)
- [x] **[T187 · 复用 · Pi Claude Bridge](https://github.com/elidickinson/pi-claude-bridge)**。[`nur.repos.colinsane.pi-claude-bridge`](https://github.com/nix-community/nur-combined/blob/HEAD/repos/colinsane/pkgs/by-name/pi-claude-bridge/package.nix) 0.13.3。已有带更新脚本的 Pi 扩展，按宿主扩展安装。
  - AUR [`pi-ext-claude-bridge`](https://aur.archlinux.org/packages/pi-ext-claude-bridge)
- [x] **[T188 · 复用 · AionUi](https://www.aionui.com/)**。[`llm-agents#aionui`](https://github.com/numtide/llm-agents.nix/tree/main/packages/aionui) 2.2.2。x86_64 Linux 桌面已覆盖，源码与二进制只保留一个入口。
  - AUR [`aionui`](https://aur.archlinux.org/packages/aionui)、[`aionui-bin`](https://aur.archlinux.org/packages/aionui-bin)

## 10 · 此前提及的 IDE、终端与连接工具

- [x] **[T189 · 复用 · VS Code 及命令行](https://code.visualstudio.com/)**。[`pkgs.vscode`](https://search.nixos.org/packages?channel=unstable&query=vscode) 1.150.0。复用 VS Code 主程序和随附 code 命令，未确认独立 CLI 包。
  - AUR [`visual-studio-code-bin`](https://aur.archlinux.org/packages/visual-studio-code-bin)、[`visual-studio-code-cli-bin`](https://aur.archlinux.org/packages/visual-studio-code-cli-bin)、[`visual-studio-code-electron-bin`](https://aur.archlinux.org/packages/visual-studio-code-electron-bin)、[`visual-studio-code-insiders-bin`](https://aur.archlinux.org/packages/visual-studio-code-insiders-bin)、[`visual-studio-code-live-bin`](https://aur.archlinux.org/packages/visual-studio-code-live-bin)、[`code-git`](https://aur.archlinux.org/packages/code-git)
- [x] **[T190 · 复用 · WorkBuddy 桌面](https://www.workbuddy.cn/app)**。[`nur.repos.MCSeekeri.workbuddy`](https://github.com/nix-community/nur-combined/tree/main/repos/MCSeekeri/pkgs/workbuddy)。5.11.8 系列。仅复用已核对的桌面入口，不把地区渠道全部视为等价。
  - AUR [`workbuddy`](https://aur.archlinux.org/packages/workbuddy)、[`workbuddy-agent`](https://aur.archlinux.org/packages/workbuddy-agent)、[`workbuddy-bin`](https://aur.archlinux.org/packages/workbuddy-bin)、[`workbuddy-cn-bin`](https://aur.archlinux.org/packages/workbuddy-cn-bin)、[`workbuddy-international`](https://aur.archlinux.org/packages/workbuddy-international)、[`workbuddy-international-bin`](https://aur.archlinux.org/packages/workbuddy-international-bin)、[`workbuddy-intl-agent`](https://aur.archlinux.org/packages/workbuddy-intl-agent)
- [x] **[T191 · 无包 · Cursor Usage](https://grok.com/dashboard/usage)**。快照标题与所附 Grok 用量页不一致，只是网页入口，未确认独立客户端。
- [x] **[T192 · 复用 · tmux](https://github.com/tmux/tmux/wiki)**。[`pkgs.tmux`](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/tm/tmux) 3.8。已有 x86_64-linux 主程序，对应渠道合并。
  - AUR [`tmux-git`](https://aur.archlinux.org/packages/tmux-git)
- [x] **[T193 · 复用 · Zellij](https://zellij.dev)**。[`pkgs.zellij`](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/ze/zellij) 0.46.1。已有 x86_64-linux 主程序，对应渠道合并。
  - AUR [`zellij-git`](https://aur.archlinux.org/packages/zellij-git)、[`zellij-no-mouse-resize-bin`](https://aur.archlinux.org/packages/zellij-no-mouse-resize-bin)
- [x] **[T194 · 复用 · OpenSSH 客户端和服务](http://www.openssh.org/portable.html)**。[`pkgs.openssh`](https://search.nixos.org/packages?channel=unstable&query=openssh) 10.6p2。标准客户端和服务端已有维护，HPN、SELinux 等补丁不并入。
  - AUR [`openssh-git`](https://aur.archlinux.org/packages/openssh-git)、[`openssh-gssapi`](https://aur.archlinux.org/packages/openssh-gssapi)、[`openssh-hpn`](https://aur.archlinux.org/packages/openssh-hpn)、[`openssh-selinux`](https://aur.archlinux.org/packages/openssh-selinux)
- [x] **[T195 · 复用 · Tailscale](https://tailscale.com)**。[`pkgs.tailscale`](https://github.com/NixOS/nixpkgs/tree/nixos-unstable/pkgs/by-name/ta/tailscale) 1.106.5。已有 x86_64-linux 主程序，对应渠道合并。
  - AUR [`tailscale-git`](https://aur.archlinux.org/packages/tailscale-git)、[`tailscale-unstable-bin`](https://aur.archlinux.org/packages/tailscale-unstable-bin)
- [x] **[T196 · 复用 · WireGuard 核心工具和实现](https://www.wireguard.com/)**。[`pkgs.wireguard-tools`](https://search.nixos.org/packages?channel=unstable&query=wireguard-tools) 1.0.20260223。内核实现由系统提供，另有 pkgs.wireguard-go，不引入 DKMS。
  - AUR [`wireguard-tools-git`](https://aur.archlinux.org/packages/wireguard-tools-git)、[`wireguard-go`](https://aur.archlinux.org/packages/wireguard-go)、[`wireguard-go-git`](https://aur.archlinux.org/packages/wireguard-go-git)、[`wireguard-dkms`](https://aur.archlinux.org/packages/wireguard-dkms)、[`wireguard-module-git`](https://aur.archlinux.org/packages/wireguard-module-git)
- [x] **[T197 · 复用 · Clash Verge 与 Rev](https://github.com/zzzgydi/clash-verge/tree/main)**。[`pkgs.clash-verge-rev`](https://search.nixos.org/packages?channel=unstable&query=clash-verge-rev) 2.5.2。覆盖 Rev，原版和自动构建不混用。
  - AUR [`clash-verge-bin`](https://aur.archlinux.org/packages/clash-verge-bin)、[`clash-verge-rev`](https://aur.archlinux.org/packages/clash-verge-rev)、[`clash-verge-rev-autobuild-bin`](https://aur.archlinux.org/packages/clash-verge-rev-autobuild-bin)、[`clash-verge-rev-bin`](https://aur.archlinux.org/packages/clash-verge-rev-bin)
- [x] **[T198 · 复用 · Docker 与 Docker Desktop](https://www.docker.com/)**。[`pkgs.docker`](https://search.nixos.org/packages?channel=unstable&query=docker) 29.10.1。覆盖 Docker Engine，未把 Desktop 视作同一产品。
  - AUR [`docker-git`](https://aur.archlinux.org/packages/docker-git)、[`docker-desktop`](https://aur.archlinux.org/packages/docker-desktop)
- [x] **[T199 · 复用 · Git 开发渠道](https://git-scm.com/)**。[`pkgs.git`](https://search.nixos.org/packages?channel=unstable&query=git) 2.56.1。使用稳定 Git，next 和 Git 快照仅作对照。
  - AUR [`git-git`](https://aur.archlinux.org/packages/git-git)、[`git-next`](https://aur.archlinux.org/packages/git-next)

## 验收记录

2026-12-16，以本仓库锁定的 nixpkgs 26.05 在临时 Nix store 中执行。以下 13 项均通过 `nix build --no-link`。逐项核对 flake packages、legacyPackages、overlay、NUR 入口和对应 checks 的 drvPath 相同。另用上文的 unstable 求值全部配方。下列结果仅覆盖列出的测试，未使用真实账号、令牌、设备或用量记录，未安装到宿主系统。

### P0

- **T001 · paseo-bun 0.21.3-bun.1**。按 `bun-aot-vX.Y.Z-bun.N` 周更完整 x64 AOT 归档。归档 SHA-256 与发行摘要一致。CLI 报告 `0.21.3`，桌面报告 `Paseo Bun Desktop 0.21.3-bun.1`。检查 ELF、原生模块、图标和桌面文件，在虚拟 KWin 启动 WebKit 界面并核对同目录 daemon 的真实可执行文件。回环测试完成启动、PTY 发送与捕获、关闭和停机。禁用中继时配对被拒绝。未测试真实跨设备配对、语音或资源用量对比。
- **T040 · codexhub 0.4.31**。按 `v` 标签周更 x86_64 AppImage。解包后复用 GTK 3 和系统库，保留 .so.5 版 libtiff。无头 `--help`、桌面版本、图标和 XWayland 窗口通过。上游未提供 `--version`，未连接飞书。
- **T060 · dsh-gtk 0.1.4**。按 `v` 标签周更源码 tar.gz，使用系统 WebKitGTK 和 Ayatana 编译。无头帮助、版本、菜单、图标、D-Bus 托盘和切换窗口通过。自动令牌获取限于默认回环地址，未连接真实 DSH 会话。

### P1

- **T002 · paseo-tray 0-unstable-2026-12-07**。每日跟踪 HEAD，本轮锁定[提交](https://github.com/ArcticLampyrid/paseo-tray/commit/82e75453cfc5ee5e901e02f9f1628ee5b4ed8305)及同一源码树的 Cargo.lock。Rust 1.98 构建，96 项测试通过、3 项按上游默认忽略，其中真实 daemon 轮询另测通过。KDE 6 Wayland 下分别使用 PATH 中的标准 Paseo 0.21.1 和 `cli_path` 指定的 Bun 版。两组均验证托盘注册、手动启停、配对窗口和中继保持关闭。
- **T017 · herdr-corral 0.1.11**。周更 x86_64 tar.xz 和同标签源码中的 seed-config 脚本。临时 Herdr 执行插件链接和 `corral.open`，验证 SCM、文件面板、PTY 和心跳。GitHub 面板未登录验证。
- **T028 · thyra 0.12.0**。周更 x64 程序与同标签字体、图标等许可文件。使用独立的 [Herdr 0.9.1-thyra.4](https://github.com/Yubo-Cao/herdr) 复核协议 22。PWA 首页、manifest、健康与 Herdr 状态接口均返回 200。未连接真实手机。

### P2

- **T061 · deepseek-harness-eac 5.3.6**。每周选有 amd64.deb 的最高稳定版。复用 Node 24.22.1、npm、ripgrep 和 libvips，重编 node-pty、sharp。比对 672 项依赖清单，验证 PNG、PTY、加载器、内部桥接 4/4 和虚拟桌面下的侧车与 Web 窗口。未连接模型。程序目录更小，包含共享依赖的完整闭包从约 1.3 GiB 增至 1.4 GiB。
- **T082 · autohand-cli 0.9.15**。周更上游 Linux x64 独立程序和同标签许可。版本、帮助与 `autohand --acp` 离线握手通过，协议 1。额外商业条款使其需允许 unfree，排除在公共缓存之外。
- **T114 · stakpak 0.3.88**。周更 x86_64 tar.gz 与同标签许可。静态命令和 `stakpak acp` 协议 1 握手通过。离线时上游更新探测会提示失败，无需模型凭据即可完成握手。

### 其他新增项

- **T032 · hc-tui 0.1.36**。周更 musl 发行包。版本检查通过。在隔离 PTY 中验证启动 Herdr Core 0.1.23、绘制界面和 Ctrl+B 后按 Q 正常脱离。锁定的 nixpkgs 需要另行提供 `hc`。
- **T033 · hapi 0.37.3**。周更 x64 baseline 归档与同标签许可。CLI 版本、帮助、本地 Hub 首页和 Runner 启停均通过。隧道、iOS 和 Android 推送均关闭。未启用常驻服务或外部中继。
- **T116 · vtcode 0.191.1**。周更无 `v` 前缀的 musl 包及同标签许可。版本、man 手册、ACP 帮助、启用 `VT_ACP_ENABLED=1` 后的协议 1 握手均通过，未调用模型。
- **T168 · token-monitor 0.109.0**。每日核对[正式标签](https://github.com/Javis603/token-monitor/releases/tag/v0.109.0)和 x64 AppImage 的 SHA-256。本轮另对照 latest-linux.yml 的 SHA-512、桌面版本、应用 package.json。产物去掉随包 Electron，验证 Koffi、定制 tokscale 和真实窗口进程使用的 nixpkgs Electron 44.10.2。合成日志按工作区和会话识别 41 个输入与 17 个输出 Token。未测真实账单和同步。虚拟显示使用 Mesa 软件渲染。

### 回归与复现

在仓库根目录执行。带图形会话的脚本需要支持用户命名空间的 Linux、Bubblewrap、KDE 6、D-Bus 及相关命令。Token Monitor 图形回归还需要 XWayland 和 xdotool。Herdr 的深度联调、真实 Tauri 窗口和两套托盘后端属于本轮额外测试。默认脚本不会安装后端、访问真实用户目录或注册服务。

```sh
python3 -m unittest discover -s scripts -p 'test_update_*.py' -v
python3 scripts/update.py --check paseo-bun paseo-tray codexhub dsh-gtk herdr-corral thyra \
  deepseek-harness-eac autohand-cli stakpak hc-tui hapi vtcode token-monitor
nix flake check --fallback --print-build-logs
scripts/test_paseo_bun.sh
scripts/test_paseo_tray.sh
scripts/test_agent_desktops.sh
scripts/test_agent_tools.sh --with-herdr
scripts/test_hapi.sh
scripts/test_token_monitor.sh
```

31 项更新回归通过，13 个新增包的线上版本或提交与锁定值一致。全仓 `nix flake check` 通过，包括 33 个公共包和 Typora 布局、运行时与 GUI 三项检查。HoKit 2.1.1 的图标已变为 512×512，修复了原配方写死 1024×1024 导致的构建失败。Botmux 配方未改动。

### 缓存与本地构建

- 本轮从仓库公开 Cachix 读取了已签名的 `cc-switch` 和 `crm`。在两个空的隔离 store 中分别模拟未命中，以及已签名的元数据对应的归档返回 404。两种情况下，`nix build --fallback` 都能本地构建测试包。没有上传、删除缓存或创建 GitHub Release。
- 按当前许可证筛选，25 个可发布包的直接输出共 2.42 GiB，合并并去重后的 655 条运行时路径共 7.41 GiB。剔除带 `cache.nixos.org-1` 签名的路径后剩 3.56 GiB。数字取自 `nix path-info --recursive --json` 的未压缩 `narSize`，仅限本次锁定版本。压缩、[上游缓存复用](https://docs.cachix.org/upstreams)及历史版本都会影响 Cachix 实际占用，应以账户用量为准。
- 自动更新完成后，若 `main` 仍为更新开始时的提交，Cachix 工作流跳过整批构建。仅本地验证了触发条件、YAML 与命令语法，未启动远程 Actions。
