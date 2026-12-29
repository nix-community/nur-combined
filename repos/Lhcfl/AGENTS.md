# 打包指南

本仓库是 Lhcfl 的个人 NUR 包集合。每个包是一个独立的 derivation，用 flakes 和
NUR 两种方式导出。新增包时按下面的步骤做。

## 目录结构

```
default.nix                  # 列出所有包，用 pkgs.callPackage 引入
flake.nix                    # 暴露 packages / checks / overlays
overlay.nix                  # 把 default.nix 转成 nixpkgs overlay
nvfetcher.toml               # 声明需要自动跟踪上游的源码
_sources/generated.nix       # nvfetcher 生成的源码与哈希，不要手改
_sources/generated.json      # nvfetcher 的版本状态
pkgs/<name>/default.nix      # 包定义；辅助文件放同一目录
```

## 新增一个包

1. 在 `pkgs/<name>/default.nix` 写 derivation。函数参数直接声明需要从 nixpkgs 取
   的依赖，让 `callPackage` 注入；不要写 `import <nixpkgs> {}`。
2. 在 `default.nix` 里加一行：

   ```nix
   <name> = pkgs.callPackage ./pkgs/<name> { };
   ```

3. 在 `README.md` 的包表格里补一行说明。
4. 构建验证：`nix build .#<name>`。
5. 提交前确认新文件已被 git 追踪（`git add`）。flake 只会把 git 追踪到的文件
   拷进 store，未追踪的目录会导致构建报
   `Path 'pkgs/<name>' ... is not tracked by Git`。

## 什么时候用 nvfetcher

需要跟随上游版本或提交、并且源码来自网络时，用 nvfetcher 管理源码和哈希，
不要手写 `fetchurl` / `fetchFromGitHub` 的 sha256。

在 `nvfetcher.toml` 添加条目：

```toml
[<name>]
# GitHub release：取最新 release tag 作为版本
src.github = "owner/repo"
fetch.github = "owner/repo"          # 或 fetch.url 下载 release asset
src.prefix = "v"                     # 上游 tag 带 v 前缀时

# 没有 tag、只有默认分支：跟踪最新 commit
# src.git = "https://github.com/owner/repo"
# fetch.github = "owner/repo"

# 一个 release 拆成多个 asset，拆成多条；或固定版本用 src.manual
```

然后在包定义里通过 `_sources/generated.nix` 取源码：

```nix
let
  sources = callPackage ../../_sources/generated.nix { };
in
stdenvNoCC.mkDerivation {
  pname = "<name>";
  inherit (sources.<name>) version src;
  # ...
}
```

运行 nvfetcher 更新 `_sources/`：

```console
$ nix develop -c nvfetcher build
```

`_sources/generated.nix` 和 `generated.json` 由 nvfetcher 生成，不要手动编辑。
仓库的 CI（`.github/workflows/update.yml`）每天会自动跑一次并提 PR。

## 常见包类型

- **纯数据/主题/字体**：`stdenvNoCC.mkDerivation`，`dontConfigure = true;`
  `dontBuild = true;`，在 `installPhase` 里用 `install` / `cp` 放到 `$out` 下。
  参考 `pkgs/everforest-medium-yazi`、`pkgs/ximosong`。
- **脚本**：`writeShellApplication`（bash）或 `writers.writeNuBin`（nu），
  把运行时命令列进 `runtimeInputs`。参考 `pkgs/chromium-markdown-reader`、
  `pkgs/show-tray-items`。

## meta 约定

每个包都要写：

```nix
meta = {
  description = "...";
  homepage = "https://...";
  license = lib.licenses.<id>;
  platforms = lib.platforms.all;      # 或 .linux 等
};
```

## 验证清单

提交前至少跑：

```console
$ nix build .#<name> --no-link --print-out-paths
$ nix flake show --no-write-lock-file
```

`flake.nix` 中 `checks = packages`，CI 会用 `nix flake check` 构建全部包，
新包若不能构建会直接失败。

## 本仓库的开发环境

```console
$ nix develop          # 提供 nvfetcher
```
