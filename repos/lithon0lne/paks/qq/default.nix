{
  sloth,
  config,
  pkgs,
  ...
}:
{
  app.package = pkgs.linuxqq-wayland-fix.override { qqPackage = pkgs.qq; };
  app.binPath = "bin/linuxqq-wayland-fix";

  flatpak.appId = "com.qq.QQ";

  dbus.policies = {
    "org.freedesktop.Notifications" = "talk";
    "org.freedesktop.portal.*" = "talk";
    "ca.desrt.dconf" = "talk";

    # 系统托盘
    "org.kde.StatusNotifierWatcher" = "talk";
  };

  gpu.enable = true;
  timeZone.enable = true;
  bubblewrap = {
    network = true;

    # NOTE: 挂载有顺序要求
    bind.rw = with sloth; [
      # 家目录挂载到 ~/.var/app/com.qq.QQ/data
      [
        (mkdir appDataDir)
        homeDir
      ]
      # QQ配置和数据目录
      (mkdir (concat' xdgConfigHome "/QQ"))

      (mkdir (concat' xdgCacheHome "/fontconfig"))
      (mkdir (concat' xdgCacheHome "/mesa_shader_cache"))
      [
        (mkdir (concat' appCacheDir "/Cache"))
        (concat' xdgConfigHome "/QQ/Cache")
      ]
      [
        (mkdir (concat' appCacheDir "/Code Cache"))
        (concat' xdgConfigHome "/QQ/Code Cache")
      ]

      # 通过xdg document portal读写别的位置的文件
      [
        (concat' runtimeDir "/doc/by-app/${config.flatpak.appId}")
        (concat' runtimeDir "/doc")
      ]
      # 可选
      (mkdir xdgDownloadDir)
      (mkdir xdgPublicShareDir)
      (mkdir (concat' homeDir "/.pki"))
    ];

    bind.ro = with sloth; [
      # QQ从这个文件读取xdg目录规范
      (concat' xdgConfigHome "/user-dirs.dirs")

      "/etc/fonts" # 复用本机的字体，不纯但能用

      "/etc/alsa"
      "/etc/static/alsa" # NixOS 的 "/etc/alsa" 中的文件是 "/etc/static/alsa" 的符号链接

      # 系统配置
      "/etc/machine-id"
      "/run/dbus/system_bus_socket"
    ];

    /**
      Flatpak 的做法
      NOTE: 这里并不能写出 "/dev/video*" 这样的通配符
      如果需要精细地挂载摄像头设备，要么写死"/dev/video0"，要么等上游跟进
    */
    bind.dev = [ "/dev" ];

    sockets = {
      wayland = true;
      x11 = true;
      pulse = true;
      pipewire = true;
    };
    env = {
      PATH =
        with pkgs;
        lib.makeBinPath [
          # pkgs.qq 中 qq-version-config.sh 需要
          coreutils
          gnused
          xdg-utils
        ];
      QQ_WAYLAND_FIX_LOG = with sloth; concat' xdgConfigHome "/QQ/linuxqq-wayland-fix.log";
      NIXOS_XDG_OPEN_USE_PORTAL = "1";
    };
  };
}
