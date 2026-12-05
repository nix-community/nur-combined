{ sloth, pkgs, ... }:
{
  app.package = pkgs.baidunetdisk;
  app.binPath = "bin/baidunetdisk";

  flatpak.appId = "com.baidu.BaiduNetdisk";

  dbus.policies = {
    "org.freedesktop.Notifications" = "talk";
    # "org.freedesktop.portal.*" = "talk";

    # 系统托盘。Electron 通过 org.kde.StatusNotifierItem-<pid>-<id> 注册图标，
    # nixpak 的 PID namespace 让 pid 固定为 2，百度网盘只创建一个托盘所以 id 为 1；
    # xdg-dbus-proxy 只支持 `.*` 后缀通配，匹配不了带连字符的名字。
    "org.kde.StatusNotifierWatcher" = "talk";
    "org.kde.StatusNotifierItem-2-1" = "own";
  };

  gpu.enable = true;
  bubblewrap = {
    network = true;

    bind.rw = with sloth; [
      [
        (mkdir appDataDir)
        homeDir
      ]
      (mkdir (concat' xdgConfigHome "/baidunetdisk"))

      (mkdir (concat' xdgCacheHome "/fontconfig"))
      (mkdir (concat' xdgCacheHome "/mesa_shader_cache"))

      # 可选
      (mkdir xdgDownloadDir)
      (mkdir xdgPublicShareDir)
      (mkdir (concat' homeDir "/.pki"))
      (concat' xdgDataHome "/recently-used.xbel") # 最近使用记录
    ];

    bind.ro = [
      "/etc/fonts"
    ];

    sockets = {
      x11 = true;
      pulse = true;
      pipewire = true;
    };
    env = {
      NIXOS_XDG_OPEN_USE_PORTAL = "1";
    };
  };
}
