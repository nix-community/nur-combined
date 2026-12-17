{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.virtualisation.miodroid;
  rootlessCfg = config.virtualisation.miodroid-rootless;
  miodroidEnabled = cfg.enable || rootlessCfg.enable;
  activeCfg = if rootlessCfg.enable then rootlessCfg else cfg;
  nvidiaCfg = activeCfg.nvidia;
  nvidiaEnabled = miodroidEnabled && nvidiaCfg.enable;
  wantVenus = nvidiaCfg.mode == null || nvidiaCfg.mode == "venus";
  miodroidPackage = if rootlessCfg.enable then rootlessCfg.package else cfg.package;
  imagePackage = if rootlessCfg.enable then rootlessCfg.imagePackage else cfg.imagePackage;
  kCfg = config.lib.kernelConfig;
  lxcUnpriv = config.virtualisation.lxc.unprivilegedContainers;
  pipewireSystemWide =
    config.services.pipewire.enable
    && config.services.pipewire.pulse.enable
    && config.services.pipewire.systemWide;
  pulseSystemWide =
    pipewireSystemWide || (config.services.pulseaudio.enable && config.services.pulseaudio.systemWide);

  rootlessUsers = lib.filterAttrs (_: u: lib.elem rootlessCfg.group u.extraGroups) config.users.users;
  hasEnoughSubIds = ranges: lib.any (r: r.count >= 131072) ranges;
  usersMissingLxcGroup = lib.attrNames (
    lib.filterAttrs (_: u: !(lib.elem "lxc-user" u.extraGroups)) rootlessUsers
  );
  usersMissingSubUids = lib.attrNames (
    lib.filterAttrs (_: u: !(hasEnoughSubIds u.subUidRanges)) rootlessUsers
  );
  usersMissingSubGids = lib.attrNames (
    lib.filterAttrs (_: u: !(hasEnoughSubIds u.subGidRanges)) rootlessUsers
  );
  flattenRanges =
    startAttr:
    lib.concatLists (
      lib.mapAttrsToList (
        name: u:
        map (r: {
          user = name;
          start = r.${startAttr};
          end = r.${startAttr} + r.count - 1;
        }) (if startAttr == "startUid" then u.subUidRanges else u.subGidRanges)
      ) rootlessUsers
    );
  findOverlap =
    ranges:
    let
      sorted = lib.sort (a: b: a.start < b.start) ranges;
      pairs = lib.zipLists sorted (lib.drop 1 sorted);
    in
    lib.findFirst (p: p.fst.end >= p.snd.start) null pairs;
  uidOverlap = findOverlap (flattenRanges "startUid");
  gidOverlap = findOverlap (flattenRanges "startGid");

  defaultImagePackageFor =
    withNvidia:
    if pkgs.stdenv.hostPlatform.isx86_64 then
      if withNvidia then
        (pkgs.callPackage ../by-name/mi/miodroid-images/package.nix { }).a13
      else
        pkgs.callPackage ../by-name/mi/miodroid/robotnix-image.nix { }
    else
      null;

  nvidiaSubmodule = lib.types.submodule {
    options = {
      enable = lib.mkEnableOption "Shiro836/waydroid-nvidia GPU acceleration (Android 13 x86_64)";

      mode = lib.mkOption {
        type = lib.types.nullOr (
          lib.types.enum [
            "nvidia-prolapse"
            "glibc-shim"
            "venus"
          ]
        );
        default = null;
        description = ''
          NVIDIA driver mode passed to `miodroid-nvidia-setup`: `nvidia-prolapse`
          (default: custom Mesa NVK + Rust RM vendor image with NVDEC video decode),
          `glibc-shim` (host NVIDIA userspace libraries inside Android), or `venus`
          (Vulkan serialized over a host socket; requires the open kernel module and
          `udmabuf`). When null, keeps whatever `miodroid.cfg` selects.
        '';
      };

      nativeGl = lib.mkOption {
        type = lib.types.nullOr (
          lib.types.enum [
            "on"
            "off"
          ]
        );
        default = null;
        description = ''
          Use the mode's own GLES driver (`nvrm` in `nvidia-prolapse`, NVIDIA GLES in
          `glibc-shim`) instead of ANGLE (`--native-gl`). Not available in `venus`.
        '';
      };

      refreshRate = lib.mkOption {
        type = lib.types.nullOr lib.types.ints.positive;
        default = null;
        description = ''
          Override the display refresh rate reported by hwcomposer in Hz (e.g. 144, 240).
          Null follows the fastest active output mode.
        '';
      };
    };
  };

  setupFlags =
    lib.optional rootlessCfg.enable "--rootless"
    ++ lib.optional (nvidiaCfg.mode != null) "--mode ${nvidiaCfg.mode}"
    ++ lib.optional (nvidiaCfg.nativeGl != null) "--native-gl ${nvidiaCfg.nativeGl}"
    ++ lib.optional (nvidiaCfg.refreshRate != null) "--refresh ${toString nvidiaCfg.refreshRate}";
  setupCommand =
    "${lib.optionalString (!rootlessCfg.enable) "sudo "}miodroid-nvidia-setup"
    + lib.optionalString (setupFlags != [ ]) " ${lib.concatStringsSep " " setupFlags}";

  rootlessHelper = pkgs.writeShellScript "miodroid-rootless-helper" ''
    set -eu

    if ${pkgs.coreutils}/bin/test -e /sys/module/binder_linux ||
      ${pkgs.gzip}/bin/gzip -cd /proc/config.gz |
      ${pkgs.gnugrep}/bin/grep -q 'CONFIG_ANDROID_BINDER_IPC=y'; then
      :
    else
      ${pkgs.kmod}/bin/modprobe binder_linux
    fi
    ${pkgs.coreutils}/bin/install -d -m 0755 /dev/binderfs
    if ! ${pkgs.util-linux}/bin/mountpoint -q /dev/binderfs; then
      ${pkgs.util-linux}/bin/mount -t binder binder /dev/binderfs
    fi

    ${pkgs.python3}/bin/python3 - <<'PYBINDER'
    import fcntl, os, struct
    with open("/dev/binderfs/binder-control", "rb") as control:
        for name in ("binder", "vndbinder", "hwbinder"):
            if not os.path.exists("/dev/binderfs/" + name):
                fcntl.ioctl(control, 0xc1086201, struct.pack("256sII", name.encode(), 0, 0))
    PYBINDER
    for node in binder vndbinder hwbinder; do
      test -e "/dev/binderfs/$node"
      ${pkgs.coreutils}/bin/chmod 0660 "/dev/binderfs/$node"
      ${pkgs.coreutils}/bin/chown root:${rootlessCfg.group} "/dev/binderfs/$node"
      ${pkgs.coreutils}/bin/ln -sfn "/dev/binderfs/$node" "/dev/$node"
    done

    test -x ${pkgs.lxc}/bin/lxc-start
    test -x ${pkgs.lxc}/libexec/lxc/lxc-user-nic
  '';

  rootlessDbusService = pkgs.writeTextFile {
    name = "miodroid-rootless-dbus-service";
    destination = "/share/dbus-1/services/id.miodro.Container.service";
    text = ''
      [D-BUS Service]
      Name=id.miodro.Container
      Exec=${pkgs.systemd}/bin/systemctl --user start miodroid-container.service
      SystemdService=miodroid-container.service
    '';
  };

  includeHostBinderNodes = rootlessCfg.enable && rootlessCfg.hostBinderfs;
  miodroidGbinderConf = pkgs.writeText "miodroid.conf" (
    ''
      [Protocol]
      Default = aidl3
      /dev/miodroid-binder = aidl3
      /dev/miodroid-vndbinder = aidl3
      /dev/miodroid-hwbinder = hidl
    ''
    + lib.optionalString includeHostBinderNodes ''
      /dev/binder = aidl3
      /dev/vndbinder = aidl3
      /dev/hwbinder = hidl
    ''
    + ''

      [ServiceManager]
      Default = aidl3
      /dev/miodroid-binder = aidl3
      /dev/miodroid-vndbinder = aidl3
      /dev/miodroid-hwbinder = hidl
    ''
    + lib.optionalString includeHostBinderNodes ''
      /dev/binder = aidl3
      /dev/vndbinder = aidl3
      /dev/hwbinder = hidl
    ''
  );

  nvidiaBootDevicesScript = pkgs.writeShellScript "miodroid-nvidia-devices" ''
    set -eu
    ${miodroidPackage}/lib/miodroid-nvidia/native/dev/driver-mode --help >/dev/null
    ${pkgs.python3}/bin/python3 -I - "${miodroidPackage}/lib/miodroid-nvidia/native/waydroid/nvidia_native.py" <<'PY'
    import importlib.util, sys
    spec = importlib.util.spec_from_file_location("nvidia_native", sys.argv[1])
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    created = mod.ensure_gpu_ready(native=True)
    if created:
        print("miodroid-nvidia: initialized", ", ".join(created))
    PY
  '';
in
{
  options.virtualisation.miodroid = {
    enable = lib.mkEnableOption "Miodroid";
    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.miodroid.override {
        withNftables = config.networking.nftables.enable;
        withNvidia = cfg.nvidia.enable;
      };
      defaultText = lib.literalExpression "pkgs.miodroid";
      description = "Miodroid package to use.";
    };
    imagePackage = lib.mkOption {
      type = lib.types.nullOr lib.types.package;
      default = defaultImagePackageFor cfg.nvidia.enable;
      defaultText = lib.literalExpression "if pkgs.stdenv.hostPlatform.isx86_64 then (if config.virtualisation.miodroid.nvidia.enable then pkgs.miodroid-images.a13 else pkgs.callPackage ../by-name/mi/miodroid/robotnix-image.nix { }) else null";
      example = lib.literalExpression "pkgs.miodroid-images.a16";
      description = ''
        Declarative system.img and vendor.img bundle to install before
        initialization. Defaults to `pkgs.miodroid-images.a13` when NVIDIA
        acceleration is enabled, our custom Robotnix LineageOS 20 build
        otherwise on x86_64-linux, and null (OTA workflow) on other platforms.
      '';
    };
    nvidia = lib.mkOption {
      type = nvidiaSubmodule;
      default = { };
      description = "NVIDIA GPU acceleration configuration (Shiro836/waydroid-nvidia).";
    };
  };

  options.virtualisation.miodroid-rootless = {
    enable = lib.mkEnableOption "experimental rootless Miodroid support";
    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.miodroid.override {
        withNftables = config.networking.nftables.enable;
        withNvidia = rootlessCfg.nvidia.enable;
      };
      defaultText = lib.literalExpression "pkgs.miodroid";
      description = "Miodroid package to use.";
    };
    imagePackage = lib.mkOption {
      type = lib.types.nullOr lib.types.package;
      default = defaultImagePackageFor rootlessCfg.nvidia.enable;
      defaultText = lib.literalExpression "if pkgs.stdenv.hostPlatform.isx86_64 then (if config.virtualisation.miodroid-rootless.nvidia.enable then pkgs.miodroid-images.a13 else pkgs.callPackage ../by-name/mi/miodroid/robotnix-image.nix { }) else null";
      example = lib.literalExpression "pkgs.miodroid-images.a16";
      description = ''
        Declarative system.img and vendor.img bundle to install before
        initialization. Defaults to `pkgs.miodroid-images.a13` when NVIDIA
        acceleration is enabled, our custom Robotnix LineageOS 20 build
        otherwise on x86_64-linux, and null (OTA workflow) on other platforms.
      '';
    };
    group = lib.mkOption {
      type = lib.types.str;
      default = "miodroid";
      example = "android";
      description = ''
        Unix group allowed to run rootless Miodroid containers. Add each
        account to this group and to lxc-user, and enable
        at least 131072 subordinate UIDs and GIDs for every account (or set
        {option}`users` / {option}`enableForAllNormalUsers`). Android
        isolated processes use IDs near 100000, so the usual 65536-ID range
        is too small. Allocate larger ranges for Android work profiles.
      '';
    };
    users = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [
        "alice"
        "bob"
      ];
      description = ''
        Users to grant rootless Miodroid access. Each listed user is added to
        {option}`group` and `lxc-user`, and given a deterministic,
        non-overlapping subordinate UID/GID range of size {option}`subIdCount`
        derived from their UID (via `mkDefault`, so explicit user ranges take
        precedence).
      '';
    };
    enableForAllNormalUsers = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Automatically grant rootless Miodroid access (group membership and
        deterministic, non-overlapping subordinate UID/GID ranges of size
        {option}`subIdCount`) to every normal user (`isNormalUser = true`).
        Every normal user must have an explicit `uid >= 1000` (or explicit
        `subUidRanges` and `subGidRanges` of at least 131072 IDs).
      '';
    };
    subIdStart = lib.mkOption {
      type = lib.types.ints.unsigned;
      default = 10000000;
      description = ''
        Base subordinate UID/GID start used when automatically allocating
        per-user ranges (`subIdStart + (uid - 1000) * subIdCount`). Defaults to
        10000000 so it stays well above NixOS's default `autoSubUidGidRange`
        allocations (which start at 100000 in 65536-ID steps).
      '';
    };
    subIdCount = lib.mkOption {
      type = lib.types.ints.positive;
      default = 2097152;
      description = ''
        Number of subordinate UIDs and GIDs allocated per rootless Miodroid
        user. Must be at least 131072 (Android isolated processes use IDs near
        100000); 2097152 leaves headroom for multiple Android work profiles.
      '';
    };
    hostBinderfs = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Prepare binderfs on the host: mount it, hand its device nodes to
        {option}`group` and keep them writable through a root oneshot service.

        Legacy compatibility option for external tools that need host Binder
        nodes. Miodroid itself always uses a private per-manager Binderfs
        namespace in rootless mode, including its desktop integration services.
      '';
    };
    imageStrategy = lib.mkOption {
      type = lib.types.enum [
        "grow"
        "overlay"
      ];
      default = "overlay";
      description = ''
        How the rootless container gets a writable Android system and vendor
        image.

        - `grow`: copy each OTA image into the work directory, fsck
          it, grow it by 1 GiB and mount it read-write. Self-contained, but the
          images are copied and modified and Android writes into the image.
        - `overlay` (default): mount the images read-only and absorb the writes in a
          host-side fuse-overlayfs overlay, the way rootful Miodroid and Valve's
          Lepton do. No image growth and no per-start fsck, and the OTA images
          stay pristine.

        Keep this in sync with
        {option}`programs.miodroid-rootless.imageStrategy` in the home-manager
        module, which starts the same container.
      '';
    };
    nvidia = lib.mkOption {
      type = nvidiaSubmodule;
      default = { };
      description = "NVIDIA GPU acceleration configuration for rootless Miodroid (Shiro836/waydroid-nvidia).";
    };
  };

  options.users.users = lib.mkOption {
    type = lib.types.attrsOf (
      lib.types.submodule (
        { name, config, ... }:
        let
          userCfg = config;
          managed =
            rootlessCfg.enable
            && (
              (rootlessCfg.enableForAllNormalUsers && userCfg.isNormalUser) || lib.elem name rootlessCfg.users
            );
          canAutoRange = userCfg.uid != null && userCfg.uid >= 1000;
          rangeStart = rootlessCfg.subIdStart + (userCfg.uid - 1000) * rootlessCfg.subIdCount;
        in
        {
          config = lib.mkIf managed {
            extraGroups = [ rootlessCfg.group ] ++ lib.optional lxcUnpriv "lxc-user";
            subUidRanges = lib.mkIf canAutoRange (
              lib.mkDefault [
                {
                  startUid = rangeStart;
                  count = rootlessCfg.subIdCount;
                }
              ]
            );
            subGidRanges = lib.mkIf canAutoRange (
              lib.mkDefault [
                {
                  startGid = rangeStart;
                  count = rootlessCfg.subIdCount;
                }
              ]
            );
          };
        }
      )
    );
  };

  config = lib.mkIf miodroidEnabled {
    assertions = [
      {
        assertion = !(cfg.enable && rootlessCfg.enable);
        message = "Choose one Miodroid mode per configuration: rootful or rootless.";
      }
      {
        assertion = lib.versionAtLeast (lib.getVersion config.boot.kernelPackages.kernel) "4.18";
        message = "Miodroid needs user namespace support to work properly";
      }
      {
        assertion = !nvidiaEnabled || pkgs.stdenv.hostPlatform.isx86_64;
        message = "Miodroid NVIDIA acceleration (Shiro836/waydroid-nvidia v0.2.0) is only supported on x86_64-linux.";
      }
      {
        assertion = !nvidiaEnabled || (miodroidPackage.passthru.withNvidia or false);
        message = "Miodroid NVIDIA acceleration requires a package built with `withNvidia = true` (e.g. `pkgs.miodroid-nvidia`).";
      }
      {
        assertion =
          !(nvidiaEnabled && nvidiaCfg.mode == "glibc-shim") || config.hardware.graphics.enable32Bit;
        message = "Miodroid NVIDIA `glibc-shim` mode requires 32-bit host NVIDIA libraries (`hardware.graphics.enable32Bit = true`).";
      }
      {
        assertion = !(nvidiaEnabled && nvidiaCfg.mode == "venus" && nvidiaCfg.nativeGl == "on");
        message = "Miodroid NVIDIA `venus` mode uses ANGLE on Venus and has no native GLES driver; set `nvidia.nativeGl = \"off\"` or `null`.";
      }
      {
        assertion = !rootlessCfg.enable || rootlessCfg.subIdCount >= 131072;
        message = "virtualisation.miodroid-rootless.subIdCount must be at least 131072 (Android isolated processes use IDs near 100000).";
      }
      {
        assertion = !rootlessCfg.enable || !lxcUnpriv || usersMissingLxcGroup == [ ];
        message = "Rootless Miodroid users in group '${rootlessCfg.group}' must also be in group 'lxc-user': ${lib.concatStringsSep ", " usersMissingLxcGroup}";
      }
      {
        assertion = !rootlessCfg.enable || usersMissingSubUids == [ ];
        message = "Rootless Miodroid users require a subUidRanges entry with count >= 131072 (NixOS autoSubUidGidRange only allocates 65536). Missing/undersized for: ${lib.concatStringsSep ", " usersMissingSubUids}. Set an explicit uid >= 1000 with virtualisation.miodroid-rootless.users/enableForAllNormalUsers or configure users.users.<name>.subUidRanges.";
      }
      {
        assertion = !rootlessCfg.enable || usersMissingSubGids == [ ];
        message = "Rootless Miodroid users require a subGidRanges entry with count >= 131072 (NixOS autoSubUidGidRange only allocates 65536). Missing/undersized for: ${lib.concatStringsSep ", " usersMissingSubGids}. Set an explicit uid >= 1000 with virtualisation.miodroid-rootless.users/enableForAllNormalUsers or configure users.users.<name>.subGidRanges.";
      }
      {
        assertion = !rootlessCfg.enable || uidOverlap == null;
        message =
          if uidOverlap == null then
            ""
          else
            "Overlapping subordinate UID ranges for rootless Miodroid users: ${uidOverlap.fst.user} (${toString uidOverlap.fst.start}..${toString uidOverlap.fst.end}) overlaps ${uidOverlap.snd.user} (${toString uidOverlap.snd.start}..${toString uidOverlap.snd.end}).";
      }
      {
        assertion = !rootlessCfg.enable || gidOverlap == null;
        message =
          if gidOverlap == null then
            ""
          else
            "Overlapping subordinate GID ranges for rootless Miodroid users: ${gidOverlap.fst.user} (${toString gidOverlap.fst.start}..${toString gidOverlap.fst.end}) overlaps ${gidOverlap.snd.user} (${toString gidOverlap.snd.start}..${toString gidOverlap.snd.end}).";
      }
    ];

    system.requiredKernelConfig = [
      (kCfg.isEnabled "ANDROID_BINDER_IPC")
      (kCfg.isEnabled "ANDROID_BINDERFS")
      (kCfg.isEnabled "MEMFD_CREATE")
    ]
    ++ lib.optionals rootlessCfg.enable [
      (kCfg.isEnabled "USER_NS")
      (kCfg.isEnabled "FUSE_FS")
    ];

    boot.kernelParams = [ "psi=1" ];
    # Rootless mode needs the binder driver available to mount its own
    # binderfs from inside the container. Loading it here is what replaced the
    # helper's "modprobe binder_linux": NixOS treats a module that is missing
    # (because it is built in) as a non-fatal failure.
    boot.kernelModules = [
      "binder_linux"
    ]
    ++ lib.optional (nvidiaEnabled && wantVenus) "udmabuf";

    boot.extraModprobeConfig = lib.mkIf rootlessCfg.enable ''
      options binder_linux devices=binder,vndbinder,hwbinder
    '';

    services.udev.extraRules = lib.mkIf (rootlessCfg.enable && rootlessCfg.hostBinderfs) ''
      KERNEL=="binder", GROUP="${rootlessCfg.group}", MODE="0660"
      KERNEL=="vndbinder", GROUP="${rootlessCfg.group}", MODE="0660"
      KERNEL=="hwbinder", GROUP="${rootlessCfg.group}", MODE="0660"
    '';

    services.udev.packages = lib.mkIf nvidiaEnabled [ miodroidPackage ];
    systemd.tmpfiles.packages = lib.mkIf (nvidiaEnabled && cfg.enable) [ miodroidPackage ];

    environment.etc."gbinder.d/miodroid.conf".source = miodroidGbinderConf;

    environment.sessionVariables =
      lib.optionalAttrs rootlessCfg.enable {
        MIODROID_ROOTLESS = lib.mkDefault "1";
        MIODROID_ROOTLESS_OVERLAY = lib.mkDefault (
          if rootlessCfg.imageStrategy == "overlay" then "1" else "0"
        );
      }
      // lib.optionalAttrs pulseSystemWide {
        PULSE_RUNTIME_PATH = lib.mkDefault "/run/pulse";
      };

    systemd.sockets.pipewire-pulse = lib.mkIf pipewireSystemWide {
      socketConfig.SocketMode = lib.mkDefault "0666";
    };

    security.pam.loginLimits = lib.mkIf rootlessCfg.enable [
      {
        domain = "@${rootlessCfg.group}";
        item = "nice";
        type = "-";
        value = "-20";
      }
      {
        domain = "@${rootlessCfg.group}";
        item = "rtprio";
        type = "-";
        value = "40";
      }
    ];

    systemd.user.settings.Manager = lib.mkIf rootlessCfg.enable {
      DefaultLimitNICE = lib.mkDefault "-20";
      DefaultLimitRTPRIO = lib.mkDefault "40";
    };

    # Rootless mode mounts the images and the overlays with fuse2fs and
    # fuse-overlayfs as the invoking user, so it needs both the setuid
    # fusermount3 wrappers and user_allow_other in /etc/fuse.conf. Setting
    # userAllowOther alone does nothing: nixpkgs writes fuse.conf and the
    # wrappers only when programs.fuse.enable is on.
    # LXC requires privileged mapping helpers. account-utils-based NixOS
    # configurations disable the shadow wrappers by default; its socket-based
    # replacement is not detected as a mapping helper by LXC.
    security.wrappers.newuidmap.enable = lib.mkIf rootlessCfg.enable (lib.mkForce true);
    security.wrappers.newgidmap.enable = lib.mkIf rootlessCfg.enable (lib.mkForce true);

    programs.fuse = lib.mkIf rootlessCfg.enable {
      enable = true;
      userAllowOther = true;
    };

    environment.systemPackages = [
      miodroidPackage
    ]
    ++ lib.optional rootlessCfg.enable rootlessDbusService;

    environment.etc."miodroid-extra/images" = lib.mkIf (imagePackage != null) {
      source = imagePackage;
    };

    environment.etc."miodroid-nvidia/defaults.env" =
      lib.mkIf
        (
          nvidiaEnabled
          && (nvidiaCfg.mode != null || nvidiaCfg.nativeGl != null || nvidiaCfg.refreshRate != null)
        )
        {
          text =
            lib.optionalString (nvidiaCfg.mode != null) ''
              : "''${MIODROID_NVIDIA_DEFAULT_MODE:=${lib.escapeShellArg nvidiaCfg.mode}}"
            ''
            + lib.optionalString (nvidiaCfg.nativeGl != null) ''
              : "''${MIODROID_NVIDIA_DEFAULT_NATIVE_GL:=${lib.escapeShellArg nvidiaCfg.nativeGl}}"
            ''
            + lib.optionalString (nvidiaCfg.refreshRate != null) ''
              : "''${MIODROID_NVIDIA_DEFAULT_REFRESH:=${toString nvidiaCfg.refreshRate}}"
            '';
        };

    networking.firewall = {
      trustedInterfaces = lib.mkIf cfg.enable [
        "miodroid0"
        (if config.networking.nftables.enable then "miodro-*" else "miodro-+")
      ];
      interfaces.lxcbr0 = lib.mkIf rootlessCfg.enable {
        allowedUDPPorts = [
          53
          67
        ];
        allowedTCPPorts = [ 53 ];
      };
      extraForwardRules =
        lib.mkIf (config.networking.nftables.enable && config.networking.firewall.filterForward)
          (
            lib.optionalString cfg.enable ''
              iifname { "miodroid0", "miodro-*" } accept
              oifname { "miodroid0", "miodro-*" } accept
            ''
            + lib.optionalString rootlessCfg.enable ''
              iifname "lxcbr0" accept
              oifname "lxcbr0" accept
            ''
          );
    };

    virtualisation.lxc = {
      enable = true;
      # Unprivileged containers bring lxc-net (the lxcbr0 bridge with NAT and
      # dnsmasq) and the setuid lxc-user-nic helper that rootless Miodroid
      # needs. mkDefault so a user can still turn them off deliberately.
      unprivilegedContainers = lib.mkIf rootlessCfg.enable (lib.mkDefault true);
      usernetConfig = lib.mkIf rootlessCfg.enable (
        lib.mkDefault "@${rootlessCfg.group} veth lxcbr0 64\n"
      );
    };

    users.groups.${rootlessCfg.group} = lib.mkIf rootlessCfg.enable { };

    systemd.services = {
      lxc-net = lib.mkIf (rootlessCfg.enable && config.networking.nftables.enable) {
        path = [ pkgs.nftables ];
      };

      miodroid-rootless-helper = lib.mkIf (rootlessCfg.enable && rootlessCfg.hostBinderfs) {
        description = "Miodroid rootless host preparation";
        wantedBy = [ "multi-user.target" ];
        after = [
          "systemd-modules-load.service"
          "systemd-udev-settle.service"
        ];
        serviceConfig = {
          Type = "oneshot";
          ExecStart = rootlessHelper;
          RemainAfterExit = true;
        };
      };

      miodroid-nvidia-devices =
        lib.mkIf (rootlessCfg.enable && rootlessCfg.nvidia.enable && nvidiaCfg.mode != "venus")
          {
            description = "Initialize /dev/nvidia* device nodes for rootless Miodroid";
            wantedBy = [ "multi-user.target" ];
            wants = [ "sys-subsystem-miodroid_nvidia-render.device" ];
            after = [ "sys-subsystem-miodroid_nvidia-render.device" ];
            path = (miodroidPackage.passthru.runtimePath or [ ]) ++ [ config.system.path ];
            serviceConfig = {
              Type = "oneshot";
              ExecStart = nvidiaBootDevicesScript;
              RemainAfterExit = true;
            };
          };

      miodroid-container = lib.mkIf cfg.enable (
        {
          description = "Miodroid Container";
          wantedBy = [ "multi-user.target" ];

          serviceConfig = {
            Type = "dbus";
            UMask = "0022";
            ExecStart = "${miodroidPackage}/bin/miodroid container start";
            BusName = "id.miodro.Container";
          };
        }
        // lib.optionalAttrs cfg.nvidia.enable {
          wants = [ "sys-subsystem-miodroid_nvidia-render.device" ];
          after = [ "sys-subsystem-miodroid_nvidia-render.device" ];
          path = (miodroidPackage.passthru.runtimePath or [ ]) ++ [ config.system.path ];
          preStart = ''
            if [ -f /var/lib/miodroid/miodroid.cfg ] && ${pkgs.gnugrep}/bin/grep -q '^nvidia_driver_mode[[:space:]]*=' /var/lib/miodroid/miodroid.cfg; then
              ${miodroidPackage}/lib/miodroid-nvidia/native/dev/driver-mode verify-active
            elif [ ! -f /var/lib/miodroid/miodroid.cfg ]; then
              echo "miodroid-nvidia: run '${setupCommand}' (and again after every NVIDIA driver update)"
            fi
          '';
        }
      );
    };

    systemd.user.services.miodroid-venus = lib.mkIf (nvidiaEnabled && wantVenus) {
      description = "Venus vtest render server for Miodroid NVIDIA";
      wantedBy = [ "default.target" ];
      serviceConfig = {
        Type = "simple";
        ExecStart =
          if rootlessCfg.enable then
            "${miodroidPackage}/lib/miodroid-nvidia/virgl_test_server --venus --multi-clients --socket-path %t/miodroid-venus/venus.sock"
          else
            "${miodroidPackage}/lib/miodroid-nvidia/virgl_test_server --venus --multi-clients --socket-path /run/miodroid-venus/venus.sock";
        Environment = [
          "RENDER_SERVER_EXEC_PATH=${miodroidPackage}/lib/miodroid-nvidia/virgl_render_server"
          "LD_LIBRARY_PATH=${miodroidPackage}/lib/miodroid-nvidia:${pkgs.vulkan-loader}/lib:/run/opengl-driver/lib"
        ];
        Restart = "on-failure";
        RestartSec = 1;
      }
      // lib.optionalAttrs rootlessCfg.enable {
        RuntimeDirectory = "miodroid-venus";
        RuntimeDirectoryMode = "0700";
      };
    };

    systemd.tmpfiles.rules = [
      "d /var/lib/misc 0755 root root -"
    ];

    services.dbus.packages = lib.mkIf cfg.enable [ miodroidPackage ];
  };
}
