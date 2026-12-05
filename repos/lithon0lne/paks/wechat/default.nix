{ sloth, pkgs, ... }:
{
  app.package = pkgs.wechat-uos;
  app.binPath = "bin/wechat-uos";

  flatpak.appId = "com.wechat.WeChat";

  dbus.policies = {
    "org.freedesktop.Notifications" = "talk";
    "org.freedesktop.portal.*" = "talk";
    "ca.desrt.dconf" = "talk";

    # 系统托盘
    "org.kde.StatusNotifierWatcher" = "talk";
    "org.kde.*" = "own";
  };

  gpu.enable = true;
  bubblewrap = {
    network = true;

    # NOTE: 挂载有顺序要求
    bind.rw = with sloth; [
      # 家目录挂载到 ~/.var/app/com.wechat.WeChat/data
      [
        (mkdir appDataDir)
        homeDir
      ]
      # 微信配置和数据目录
      [
        (mkdir appConfigDir)
        (concat' homeDir "/.xwechat")
      ]
      (mkdir (concat' xdgDocumentsDir "/xwechat_files"))

      (mkdir (concat' xdgConfigHome "/fcitx"))
      (mkdir (concat' xdgConfigHome "/pulse"))
      (mkdir (concat' xdgCacheHome "/fontconfig"))
      (mkdir (concat' xdgCacheHome "/mesa_shader_cache"))
      (mkdir (concat' xdgCacheHome "/nvidia"))
      (mkdir (concat' xdgCacheHome "/profiles"))
      (mkdir (concat' xdgCacheHome "/radv_builtin_shaders"))

      # 可选
      (mkdir xdgDownloadDir)
      (mkdir xdgPublicShareDir)
      (mkdir (concat' homeDir "/.pki"))
    ];

    bind.ro = with sloth; [
      # 微信从这个文件读取xdg目录规范
      (concat' xdgConfigHome "/user-dirs.dirs")

      # 微信会在家目录创建一个意义不明的隐藏文件，我拒绝保留它
      [
        "/dev/null"
        (concat' homeDir "/.sys1og.conf")
      ]

      "/etc/fonts" # 复用本机的字体，不纯但能用

      "/etc/alsa"
      "/etc/static/alsa" # NixOS 的 "/etc/alsa" 中的文件是 "/etc/static/alsa" 的符号链接

      # 系统配置
      "/etc/machine-id"
      "/etc/localtime"
      "/etc/passwd"
      [
        "/dev/null"
        "/etc/nsswitch.conf"
      ]
      [
        # 不必要但是加上就没有lsblk的报错
        "/var/empty"
        "/sys/dev/block"
      ]
    ];

    /**
      Flatpak 的做法
      NOTE: 这里并不能写出 "/dev/video*" 这样的通配符
      如果需要精细地挂载摄像头设备，要么写死"/dev/video0"，要么等上游跟进
    */
    bind.dev = [ "/dev" ];

    sockets = {
      x11 = true;
      pulse = true;
      pipewire = true;
    };
    env = {
      PATH = with pkgs; lib.makeBinPath [ xdg-utils ];
      NIXOS_XDG_OPEN_USE_PORTAL = "1";
    };
  };
}
