# nur-packages

**Lhcfl 的个人 [NUR](https://github.com/nix-community/NUR) 仓库**

## 使用

通过 NUR：

```nix
inputs.nur.url = "github:nix-community/NUR";

# import nur.modules.nixos.default 或叠加 nur.overlays.default 之后
environment.systemPackages = [ pkgs.nur.repos.Lhcfl.ximosong ];
```

直接用本 flake：

```nix
inputs.nur-lhcfl.url = "github:Lhcfl/nur-packages";
nixpkgs.overlays = [ inputs.nur-lhcfl.overlays.default ];
```

或者不用配置、直接用 flake：

```console
$ nix build github:Lhcfl/nur-packages#ximosong
$ nix run github:Lhcfl/nur-packages#show-tray-items
```

## 包

| 包名 | 说明 |
| --- | --- |
| `chromium-markdown-reader` | Markdown → MathML + 代码高亮的 HTML，chromium app 窗口打开 |
| `everforest-medium-yazi` | Yazi 的 Everforest Medium 主题 |
| `show-tray-items` | 列出 StatusNotifierWatcher 里注册的任务栏图标 |
| `ximosong` | 戏墨宋 SC 字体（四字重 + 水墨标题体两字重，OFL-1.1） |

## 许可

MIT
