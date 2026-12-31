# 雷神 microVM

nixo6n 通过 [microvm.nix 宿主模块](../o6n/leigod.nix) 管理这台 ARM64 NixOS guest。QEMU/KVM 使用 2 vCPU 和 512 MiB 内存，两个 vCPU 分别绑定宿主 CPU 0、1。网络通过 bond0 上的 macvtap 接入，使用 VEPA 和 vhost-net。官方服务负责创建 vm0 和注册 runner。

## 修改配置

[configuration.nix](configuration.nix) 顶部集中设置局域网参数。

| 变量 | 用途 |
| --- | --- |
| `ssidRadio0` | App 读取的 `wireless.default_radio0.ssid` |
| `ssidRadio1` | App 读取的 `wireless.default_radio1.ssid` |
| `mac` | macvtap 和 br-lan 共用的 MAC |
| `address` | 主路由给 br-lan 保留的 DHCP 地址，用于空闲 DNS 转发 |
| `upstream` | 上游 DNS，供 guest 解析和空闲 DNS 转发使用 |

两个 SSID 可以独立设置。服务每次启动时将它们写入 UCI，手动修改这两个字段会在下次启动时被覆盖。guest 没有无线硬件，不创建热点或模拟关联客户端。更改 MAC 或地址时要同步更新主路由的 DHCP 保留项。

客户端网关和 DNS 都指向 guest，App 通过 TCP 5588 管理加速。空闲时 UDP 和 TCP 53 转发到上游，加速进程启动后接管 DNS。停止整台 VM 前，需要继续联网的客户端应先切回主路由。

## 构建和维护

从仓库根目录运行。宿主配置启用了 `restartIfChanged`，切换含 runner 更新的系统会中断加速。

```sh
nix build .#nixosConfigurations.nixo6n.config.system.build.toplevel --no-link
sudo nixos-rebuild switch --flake .#nixo6n
systemctl status microvm@leigod --no-pager
sudo leigod-console 'systemctl is-active leigod; ip -4 addr show br-lan'
sudo leigod-console 'uci get wireless.default_radio0.ssid; uci get wireless.default_radio1.ssid'
sudo leigod-console 'nft list tables; ip rule; ip route show table 100'
```

`leigod-console` 通过宿主私有的 `/var/lib/microvms/leigod/console.sock` 操作 guest root 串口。支持 `--socket`、`--stdin FILE`（`-` 读取标准输入）、`--timeout` 和命令退出码。超时后 guest 命令可能仍在运行。guest 不开放 SSH。宿主直连 macvtap 受限，可用串口和局域网客户端验证。

宿主通过 `systemctl start|stop|restart microvm@leigod` 管理整机。只重启加速程序用 `sudo leigod-console 'systemctl restart leigod'`。宿主日志用 `journalctl -u microvm@leigod`，guest 日志可能包含令牌，分享前需脱敏。

## 持久状态

`/var/lib/microvms/leigod` 归 `microvm:kvm` 所有，权限为 `0700`，保护 root 串口和持久数据。启动时，microvm.nix 会复用已有的 `state.img`，缺盘时自动创建 256 MiB 的 ext4 状态盘。

microvm.nix 负责创建 `seed/` 目录。首次启动或重建状态盘时，guest 需要从只读共享复制 `seed/acc-gw.router.arm64` 和 `seed/config/`。保留这两项即可在缺盘时自动初始化。原生更新、绑定信息、配置及任务状态保存在状态盘，重建后可能需要重新绑定。

`current`、`booted` 和 `toplevel` 由官方服务维护。guest 随宿主 flake 更新。回滚系统不会回滚状态盘，备份或恢复盘文件前先停 VM。

## 组件与构建

| 组件 | 职责 |
| --- | --- |
| [leigod-host](host/package.nix) | 安装串口工具，向官方注册钩子追加绑核程序 |
| [leigod-ubus](guest/ubus.nix) | 通过 libuci 读取配置，直接用 [rtnetlink](guest/rtnetlink.hpp) 查询 br-lan 的 IPv4 地址和主路由表默认网关，从 `/etc/resolv.conf` 读取 DNS |
| [leigod-guest](guest/package.nix) | 将[进程监督](guest/supervisor.nix)和[网络管理](guest/network.nix)放入同一 bin 目录。监督进程从该目录调用 leigod-network，DNS 和策略路由只依赖网络包 |
| [leigod-accelerated-tools](guest/package.nix) | 为加快命令启动，将 [BusyBox 命令](guest/applets.nix)、[iptables-nft](guest/iptables.nix)、[ps](guest/ps.sh) 和 [UCI](guest/uci.sh) 合并到服务私有的只读 tmpfs |

UCI 包装仅对两个小米硬件探测键 `misc.hardware.displayName` 和 `misc.hardware.model` 静默处理缺失提示，保留真实输出和退出码。iptables 的动态加载器和启动库也在 tmpfs，扩展按需从原包加载。整个工具目录约 6 MiB。合并时要保留真实文件和 BusyBox 相对链接，指向 Nix store 的绝对链接会重新引入 9p 请求。

```sh
nix build --no-link .#nixosConfigurations.nixo6n.config.system.build.leigodHost
guest=.#nixosConfigurations.leigod.config.system.build.leigodGuest
nix build --no-link "$guest" "$guest.ubus" "$guest.acceleratedTools"
```

这些构建入口只属于对应的机器配置。单独构建可用 `nix build --no-link "$guest.network"` 或 `"$guest.supervisor"`。加速工具集分为 `acceleratedTools.applets`、`acceleratedTools.iptables`、`acceleratedTools.ps` 和 `acceleratedTools.uci`。运行时使用组合包和 guest 的挂载环境。
