# nur-packages

[laishulu](https://github.com/laishulu) 的个人仓库，按 [NUR](https://github.com/nix-community/NUR) 的格式组织，已收录进 NUR 索引。

## 包

| 属性 | 说明 | 平台 | 许可 |
| --- | --- | --- | --- |
| `font-sarasa-nerd` | Sarasa Term SC Nerd 字体 | 全平台 | OFL |
| `cmcc-jtydn` | 中国移动云电脑客户端（家庭云电脑 / 川云 VDI，2.34.1） | `x86_64-linux` | 专有（unfree） |
| `baidunetdisk` | 百度网盘 Linux 客户端（8.9.7） | `x86_64-linux` | 专有（unfree） |

`cmcc-jtydn` 是打包好的厂商二进制：`nix build` 会下载厂商 `.deb`（约 195 MiB）并组装一个
`buildFHSEnv`，第一次运行再把客户端复制成约 915 MiB 的可写副本。细节、依赖和已知限制见
[`pkgs/cmcc-jtydn/README.md`](./pkgs/cmcc-jtydn/README.md) 与
[`pkgs/cmcc-jtydn/ANALYSIS.md`](./pkgs/cmcc-jtydn/ANALYSIS.md)。

`baidunetdisk` 也是厂商二进制：`nix build` 会下载百度网盘的 `.deb`（约 255 MB），解包后
同样跑在 `buildFHSEnv` 里，安装目录保持只读（客户端只往 `~/.config/baidunetdisk` 写配置）。
它需要 GTK2 的 C++ 绑定（`libgtkmm-2.4.so.1`），而 nixpkgs 已经删掉了 `gtkmm2`、并把
`gtk2` 标记为待移除，所以本包自己带了一份 `gtkmm 2.24.5`，并在本地清掉 `pkgs.gtk2` 的
移除标记。细节见
[`pkgs/baidunetdisk/README.md`](./pkgs/baidunetdisk/README.md)。

## 用法

> 这个仓库已收录进 nix-community/NUR（`repos.json` 中的 `laishulu`），启用 NUR overlay 后
> 可以直接使用 `pkgs.nur.repos.laishulu.*`；下面的 flake 入口不依赖 NUR。

### flake（推荐）

```nix
{
  inputs.nur-packages.url = "github:laishulu/nur-packages";

  outputs = { self, nixpkgs, nur-packages, ... }: {
    nixosConfigurations.host = nixpkgs.lib.nixosSystem {
      modules = [
        ({ pkgs, ... }: {
          nixpkgs.config.allowUnfree = true;   # cmcc-jtydn / baidunetdisk 是专有软件
          nixpkgs.overlays = [ nur-packages.overlays.default ];
          environment.systemPackages = [ pkgs.cmcc-jtydn pkgs.baidunetdisk ];
        })
      ];
    };
  };
}
```

`allowUnfree = true` 是必须的：`cmcc-jtydn` 和 `baidunetdisk` 的 `meta.license` 是
unfree。即使不打开，这两个属性也仍然可见（NUR 索引里能搜到），但评估/构建它们会被
nixpkgs 的 unfree 检查拒绝。

### 直接运行 / 构建

flake 内部已经开了 `allowUnfree`，不需要额外设置：

```console
$ nix run github:laishulu/nur-packages#cmcc-jtydn
$ nix build github:laishulu/nur-packages#cmcc-jtydn
$ nix run github:laishulu/nur-packages#baidunetdisk
```

### 本地检出 / 传统方式

```console
$ git clone https://github.com/laishulu/nur-packages && cd nur-packages
$ nix run .#cmcc-jtydn
$ nix-build -A cmcc-jtydn
$ nix-build -A baidunetdisk --arg pkgs 'import <nixpkgs> { config.allowUnfree = true; }'
$ nix-shell -A cmcc-jtydn
```

### 通过 NUR 使用

本仓库已经收录进 nix-community/NUR。启用 NUR overlay 后即可访问
`pkgs.nur.repos.laishulu.cmcc-jtydn`、`pkgs.nur.repos.laishulu.baidunetdisk` 和
`pkgs.nur.repos.laishulu.font-sarasa-nerd`，以及
`pkgs.nur.repos.laishulu.modules.cmcc-jtydn-usb`（注意是 `modules`，不是 flake 输出名
`nixosModules`）。模块的 `package` 选项会依次找 `pkgs.cmcc-jtydn` 和
`pkgs.nur.repos.laishulu.cmcc-jtydn`，都不用显式指定。

## 维护

- 更新 nixpkgs：`nix flake update`，然后 `nix flake check`。
- 推送后想让 NUR 立刻感知更新：
  `curl -XPOST "https://nur-update.nix-community.org/update?repo=laishulu"`。
- CI 会按 `ci.nix` 只构建可自由分发（`license.free`）且可缓存的包；`cmcc-jtydn` 和
  `baidunetdisk` 因为 unfree 不会进 CI，需要用户本地构建，这是预期行为。

## 许可证

本仓库的打包脚本以 MIT 发布（见 [`LICENSE`](./LICENSE)）。打包进去的第三方软件保留其
原始许可：`font-sarasa-nerd` 为 OFL，`cmcc-jtydn` 为中国移动的专有软件，`baidunetdisk`
为百度的专有软件，本仓库不分发它们的二进制，只在构建时从厂商端点下载。
