# cmcc-jtydn 安装包分析

分析对象：`CMCC-JTYDN-UOSx86-2.34.1.deb`
（来源 <https://soho.komect.com/clientDownload> → UOS 版 AMD64，
页面 API `https://soho.komect.com/cube/h5/user/download/urls/v2/1` 返回的下载端点
`https://dl.soho.komect.com/upgrade/download/app/30da850f4d54377a`；
旧的 `ad2bcdde85d84d6a` 在 2.34.1 发布后仍继续返回 2.23.1）

- 大小：204,579,906 字节（195.10 MiB）
- SHA256：`4b8a7e2cdba86d10dcc9e00b25c7f13779dee0cfa2099205cee4db57698bccf4`
- 包结构：`debian-binary` / `control.tar.gz` / `data.tar.xz`（标准 ar）
- 解包后 `/opt/chuanyun-vdi-client`：959,380,075 字节（914.94 MiB）

## control

```
Package: cmcc-jtydn
Version: 2.34.1
License: unknown
Vendor: soho.komect.com <dingguowei@cmhi.chinamobile.com>
Architecture: amd64
Maintainer: soho.komect.com <dingguowei@cmhi.chinamobile.com>
Installed-Size: 936913             (约 915 MiB)
Depends: libgtk-3-0, libnotify4, libnss3, libxss1, libxtst6, xdg-utils,
         libatspi2.0-0, libuuid1, libsecret-1-0
Conflicts: cloud-computer-kylin
Replaces: cloud-computer-kylin
Recommends: libappindicator3-1
Homepage: https://soho.komect.com
Description:
  移动云电脑客户端
```

Depends 是典型的 Electron 依赖集（gtk3 / nss / xss / xtst / atspi / secret），
没有 Qt、没有 Xorg 服务器依赖，说明界面就是 Electron。

## 文件布局

```
/opt/chuanyun-vdi-client/
├── cmcc-jtydn                163,362,048 B (155.79 MiB)  Electron 22.3.27 主程序
├── chrome-sandbox            52,808 B       postinst chmod 4755
├── chrome_crashpad_handler
├── libEGL.so / libGLESv2.so / libffmpeg.so / libvk_swiftshader.so / libvulkan.so.1
├── launch-app.sh             启动脚本（含硬编码 /opt 路径，把 SDK 库加到 LD_LIBRARY_PATH）
├── cmcc-jtydn.desktop        postinst 会复制到 /usr/share/applications 和桌面（Exec 也硬编码 /opt）
├── logo.png / cpc_component_info.csv
├── ukiu/                     ukui.sh / ukui-etc.sh，postinst 只在 Kylin aarch64 上执行
├── resources/
│   ├── app.asar              94,797,922 B (90.41 MiB)
│   └── app.asar.unpacked/node_modules/
│       ├── chuanyunAddOn/          298,760,223 B (284.92 MiB)  主 VDI SDK
│       │                                     （Qt 5.11.3、FFmpeg 58、GStreamer、ICU）
│       │   └── ccsdk/uos/{bin,config,include,lib}
│       │       └── bin/  chuanyun-view (98,106,536 B / 93.56 MiB),
│       │                 chuanyun-redirect, fusermount3, qt.conf,
│       │                 chuanyun-redirect.service
│       └── chuanyunAddOn-zte/      329,238,905 B (313.99 MiB)  ZTE uSmartView 分支
│           └── ccsdk/{bin,config,lib}
│               └── bin/  uSmartView_VDI_Client (137,835,200 B / 131.45 MiB),
│                         QoEAgent (2,179,408 B / 2.08 MiB), bootCypc,
│                         usbredirect, fusermount3, collect_top_ten_data.sh,
│                         get_mac_info
/usr/share/applications/cmcc-jtydn.desktop
/usr/share/icons/hicolor/0x0/apps/cmcc-jtydn.png
/usr/share/doc/cmcc-jtydn/changelog.gz
```

与 2.23.1 相比，2.34.1 的文件变化：

- 不再提供 `resources/app.asar.unpacked/node_modules/netdetectAddOn/` 整个目录；
  `libnetdetect.so` 只在 ZTE 的 `ccsdk/lib` 里。
- `ccsdk/uos/bin`、`ccsdk-zte/bin` 里不再有 `99-usb-permissions.rules`、`run_app.sh`、
  `net_ping`、`zqoe.service`、`start_qoe.sh`、`monitor_qoe.sh`；`QoEAgent` 本身还在。
- 新增 `ukiu/`、`logo.png`、`cpc_component_info.csv`、`/opt/.../cmcc-jtydn.desktop`。
- 厂商 Qt 从 5.12 变为 5.11.3；Electron 仍是 22.3.27（Chrome 108.0.5359.215）。
- 厂商开始自带 `libssl.so.3` / `libcrypto.so.3`，但 `libspice-client-glib-2.0.so.8`
  仍链接 `libssl.so.1.1` / `libcrypto.so.1.1`，所以本包仍内建 OpenSSL 1.1.1w。
- 2.34.1 漏带了仍被链接的库：`libmp3lame.so.0`、`libQt5Concurrent.so.5`、
  `libQt5PrintSupport.so.5`、`libidn2.so.0`、`libcrypt.so.1`（ZTE 的 `usbredirect`
  要旧 soname），由本包补齐；`bootCypc` 的 RUNPATH 还是构建机路径
  `/home/chuanyunAddon-zte/ccsdk/lib`，需要把 ZTE 的 `ccsdk/lib` 加进
  `LD_LIBRARY_PATH` 才能找到 `libvdconn.so.1`。
- 新版 Qt 5.11.3 的 `libQt5XcbQpa.so.5` 直接链接 `libxcb-icccm.so.4`、
  `libxcb-image.so.0`、`libxcb-keysyms.so.1`、`libxcb-render-util.so.0`，而
  2.34.1 之前的 FHS 依赖集没有这组 xcb-util 库；缺了它，`chuanyun-view` 在
  `QGuiApplicationPrivate::createPlatformIntegration` 加载 `libqxcb.so` 失败后
  `qFatal`/`abort`。本包把 `xorg.xcbutilwm/image/keysyms/renderutil` 加入 FHS。

- `postinst` 引用的 `netdetectAddOn/ntsdk`、`net_ping`、`99-usb-permissions.rules`、
  `zqoe.service`、`start_qoe.sh`、`monitor_qoe.sh` 在 2.34.1 里**根本不存在**：
  `md5sums`（964 项）里没有任何匹配路径，说明这些 postinst 步骤是历史遗留、
  在本版本中会打印错误但不影响安装（脚本没有 `set -e`）。
- `app.asar` 内部没有 `/opt/chuanyun-vdi-client` 字样，主程序是路径无关的：
  Electron 以自身可执行文件位置解析 `resources/`，所以可以整体搬到任意目录运行。
- 硬编码 `/opt` 的只有 `launch-app.sh`、`cmcc-jtydn.desktop`（两份）和
  `chuanyun-redirect.service`。

## 维护脚本做了什么

`postinst`（节选）：

- `update-alternatives --install /usr/bin/cmcc-jtydn ... /opt/chuanyun-vdi-client/cmcc-jtydn`
- `chmod 4755 chrome-sandbox`（SUID sandbox）
- `chmod 4755 bin/fusermount3`、`chmod 4755 bin/chuanyun-redirect`（SUID 文件重定向）
- `setcap cap_net_raw+ep net_ping`（网络探测；2.34.1 已不带该文件）
- 复制 `fusermount3` 到 `/usr/local/bin` 并 `chown root && chmod 4755`
- `mv zqoe.service /lib/systemd/system/` → `systemctl enable/start`（2.34.1 已不带该文件）
- `mv chuanyun-redirect.service /lib/systemd/system/` → `systemctl enable/start`
- `mv 99-usb-permissions.rules /etc/udev/rules.d/` → `udevadm reload`（2.34.1 已不带该文件）
- 创建可写目录：`ccsdk/uos/{config,logs}`、`ccsdk-zte/{config,log}` 等 `chmod 777`，
  配置文件 `chmod 656`
- 把用户加入 `dialout` 组（串口/USB 设备）
- 复制 `.desktop` 到用户桌面

`preinst` / `prerm` / `postrm`：杀掉 `process_svc_guard`、`bootCypc`、`net_ping`、
`cmcc-jtydn`、`chuanyun-view`、`chuanyun-redirect`、`uSmartView_VDI_Client`、
`QoEAgent`、`usbredirect` 等进程；卸载时禁用并删除两个 systemd 服务、删除安装目录，
删除 `~/.config/CMCC-JTYDN`。

## 对打包的结论

1. **必须可写**：客户端会写安装目录里的 `config/`、`logs/`（postinst 专门放宽权限），
   所以不能直接从只读 store 运行 → 首次启动复制到 `$XDG_DATA_HOME`。
2. **不需要 patchelf**：主程序和所有 native addon 都按 UOS 的 FHS 布局构建，
   在 `buildFHSEnv` 里配齐 gtk3/nss/X11/FUSE 等即可运行；强行 `autoPatchelfHook`
   反而可能把自带的 Qt5/FFmpeg 换成 nixpkgs 版本而破坏兼容性。2.34.1 少带的那几个
   库用 nixpkgs 对应包和 Debian 10/11 的同 soname 包补，不改厂商 ELF。
3. **SUID / setcap / systemd / udev 一律不复制**：这些需要 root 改动系统状态，
   在 Nix store 语义下也无法表达。本包用启动器直接拉起 `QoEAgent` 补 QoE，
   USB 重定向则提供独立的 root FHS 守护进程 + NixOS 模块。
4. `.desktop` 的 `Exec` 硬编码 `/opt/...`，需要用自己的 launcher 覆盖。

## 与另一个“移动云电脑”客户端的区别

此前从 `ecloud.10086.cn`（移动云官网帮助中心的历史版本页）取到的是另一条产品线：

| | `Ecloud_CloudComputer_UOS_x86_V3.7.6.deb` | `CMCC-JTYDN-UOSx86-2.34.1.deb` |
| --- | --- | --- |
| 包名 | `com.cmss.saas.ecloudcomputer` 3.7.6.0 | `cmcc-jtydn` 2.34.1 |
| 来源 | ecloud.10086.cn（移动云/政企） | soho.komect.com（家庭云电脑） |
| 安装路径 | `/opt/apps/com.cmss.saas.ecloudcomputer` | `/opt/chuanyun-vdi-client` |
| 技术栈 | Qt5 自研渲染 + ZTE/H3C/CMSS 驱动 SDK | Electron 22.3.27 + 川云 VDI |
| 体积 | 488 MiB deb / 1.75 GiB 安装 | 195 MiB deb / 915 MiB 安装 |
| 额外风险 | postinst 写入 `/etc/sudoers` 的 NOPASSWD 规则 | 无 sudoers 改动 |

两者都是中国移动的云电脑客户端，但不是同一个产品，本仓库只打包后者。
