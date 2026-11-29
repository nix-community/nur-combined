{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.programs.miodroid-rootless;
  wipWarning = "programs.miodroid-rootless is experimental: enable virtualisation.miodroid-rootless on the host, add this user to the NixOS rootless group and lxc-user, and allocate at least 131072 subordinate UIDs and GIDs for this user.";

  defaultImagePackage =
    if pkgs.stdenv.hostPlatform.isx86_64 then
      if cfg.nvidia.enable then
        (pkgs.callPackage ../by-name/mi/miodroid-images/package.nix { }).a13
      else
        pkgs.callPackage ../by-name/mi/miodroid/robotnix-image.nix { }
    else
      null;

  wantVenus = cfg.nvidia.enable && (cfg.nvidia.mode == null || cfg.nvidia.mode == "venus");

  dbusSuffix = lib.optionalString (cfg.instance != null) ".i${cfg.instance}";
  busName = "id.miodro.Container${dbusSuffix}";

  env = [
    "MIODROID_ROOTLESS=1"
    "MIODROID_WORK=${cfg.workDirectory}"
    "MIODROID_ROOTLESS_OVERLAY=${if cfg.imageStrategy == "overlay" then "1" else "0"}"
    "XDG_DATA_HOME=${config.xdg.dataHome}"
  ]
  ++ lib.optional (cfg.instance != null) "MIODROID_INSTANCE=${cfg.instance}";

  defaultWorkDirectory = "${config.xdg.dataHome}/miodroid${
    lib.optionalString (cfg.instance != null) ".${cfg.instance}"
  }";

  # Commands launched from a shell or desktop entry need the same mode as the
  # user units. Keep the normal work path implicit so -I selects its own state,
  # while honoring explicit caller environment overrides.
  commonEnvExports = ''
    export MIODROID_ROOTLESS=1
    export MIODROID_ROOTLESS_OVERLAY="''${MIODROID_ROOTLESS_OVERLAY:-${
      if cfg.imageStrategy == "overlay" then "1" else "0"
    }}"
    export XDG_DATA_HOME="''${XDG_DATA_HOME:-${lib.escapeShellArg config.xdg.dataHome}}"
    ${lib.optionalString (
      cfg.instance != null
    ) ''export MIODROID_INSTANCE="''${MIODROID_INSTANCE-${lib.escapeShellArg cfg.instance}}"''}
    ${lib.optionalString (
      cfg.workDirectory != defaultWorkDirectory
    ) ''export MIODROID_WORK="''${MIODROID_WORK-${lib.escapeShellArg cfg.workDirectory}}"''}
  '';

  rootlessCliScript = pkgs.writeShellScriptBin "miodroid" ''
    ${commonEnvExports}
    exec ${cfg.package}/bin/miodroid "$@"
  '';

  rootlessNvidiaSetupScript = pkgs.writeShellScriptBin "miodroid-nvidia-setup" ''
    ${commonEnvExports}
    ${lib.optionalString (cfg.nvidia.mode != null)
      ''export MIODROID_NVIDIA_DEFAULT_MODE="''${MIODROID_NVIDIA_DEFAULT_MODE:-${lib.escapeShellArg cfg.nvidia.mode}}"''
    }
    ${lib.optionalString (cfg.nvidia.nativeGl != null)
      ''export MIODROID_NVIDIA_DEFAULT_NATIVE_GL="''${MIODROID_NVIDIA_DEFAULT_NATIVE_GL:-${lib.escapeShellArg cfg.nvidia.nativeGl}}"''
    }
    ${lib.optionalString (cfg.nvidia.refreshRate != null)
      ''export MIODROID_NVIDIA_DEFAULT_REFRESH="''${MIODROID_NVIDIA_DEFAULT_REFRESH:-${toString cfg.nvidia.refreshRate}}"''
    }
    exec ${cfg.package}/bin/miodroid-nvidia-setup --rootless "$@"
  '';

  rootlessCli = pkgs.runCommand "miodroid-rootless-cli" { } ''
    mkdir -p $out/bin $out/share/dbus-1/services
    ln -s ${rootlessCliScript}/bin/miodroid $out/bin/miodroid
    ${lib.optionalString cfg.nvidia.enable ''
      ln -s ${rootlessNvidiaSetupScript}/bin/miodroid-nvidia-setup $out/bin/miodroid-nvidia-setup
    ''}
    for entry in ${cfg.package}/share/*; do
      name=$(basename "$entry")
      if [ "$name" != "dbus-1" ]; then
        ln -s "$entry" "$out/share/$name"
      fi
    done
    cat > "$out/share/dbus-1/services/${busName}.service" <<EOF
    [D-BUS Service]
    Name=${busName}
    Exec=${pkgs.systemd}/bin/systemctl --user start miodroid-container.service
    SystemdService=miodroid-container.service
    EOF
    ln -s ${cfg.package}/etc $out/etc
  '';

  # Initialize or refresh directly against the declarative store image bundle
  # without copying multi-GiB system.img / vendor.img into $workDirectory/images.
  ensureInitialized = pkgs.writeShellScript "miodroid-ensure-initialized" ''
    set -eu

    bundle=${lib.escapeShellArg (toString cfg.imagePackage)}
    work=${lib.escapeShellArg cfg.workDirectory}
    stamp="$work/.image-bundle"
    cfg_file="$work/miodroid.cfg"

    if [ -f "$cfg_file" ] && [ -s "$stamp" ] && [ "$(cat "$stamp")" = "$bundle" ]; then
      exit 0
    fi

    # Preserve an active nvidia-prolapse vendor-image install when only restarting;
    # update the system.img symlink if the declarative bundle changed.
    if [ -f "$cfg_file" ] && ${pkgs.gnugrep}/bin/grep -q '^nvidia_prolapse_install[[:space:]]*=[[:space:]]*vendor-image' "$cfg_file"; then
      if [ -L "$work/images/system.img" ]; then
        ${pkgs.coreutils}/bin/ln -sfn "$bundle/system.img" "$work/images/system.img"
      fi
      printf '%s\n' "$bundle" > "$stamp"
      exit 0
    fi

    ${pkgs.coreutils}/bin/install -d -m 0700 "$work"
    ${cfg.package}/bin/miodroid --details-to-stdout init -f -i "$bundle"
    printf '%s\n' "$bundle" > "$stamp"
  '';

  verifyNvidiaActive = pkgs.writeShellScript "miodroid-verify-nvidia-active" ''
    set -eu
    cfg_file=${lib.escapeShellArg "${cfg.workDirectory}/miodroid.cfg"}
    if [ -f "$cfg_file" ] && ${pkgs.gnugrep}/bin/grep -q '^nvidia_driver_mode[[:space:]]*=' "$cfg_file"; then
      export PATH="${lib.makeBinPath (cfg.package.passthru.runtimePath or [ ])}:$PATH"
      exec ${cfg.package}/lib/miodroid-nvidia/native/dev/driver-mode verify-active
    fi
  '';
in
{
  options.programs.miodroid-rootless = {
    enable = lib.mkEnableOption "experimental rootless Miodroid";
    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.miodroid.override {
        withNvidia = cfg.nvidia.enable;
      };
      defaultText = lib.literalExpression "pkgs.miodroid";
      description = "Miodroid package to use.";
    };
    imagePackage = lib.mkOption {
      type = lib.types.nullOr lib.types.package;
      default = defaultImagePackage;
      defaultText = lib.literalExpression "if pkgs.stdenv.hostPlatform.isx86_64 then (if config.programs.miodroid-rootless.nvidia.enable then pkgs.miodroid-images.a13 else pkgs.callPackage ../by-name/mi/miodroid/robotnix-image.nix { }) else null";
      example = lib.literalExpression "pkgs.miodroid-images.a16";
      description = ''
        Declarative system.img and vendor.img bundle to initialize the rootless
        Miodroid instance against. Defaults to `pkgs.miodroid-images.a13` when
        NVIDIA acceleration is enabled, our custom Robotnix LineageOS 20 build
        otherwise on x86_64-linux, and null (OTA workflow) on other platforms.
      '';
    };
    workDirectory = lib.mkOption {
      type = lib.types.str;
      default = defaultWorkDirectory;
      defaultText = lib.literalExpression ''"''${config.xdg.dataHome}/miodroid"'';
      description = ''
        Writable work directory for the experimental rootless Miodroid
        instance: the images, LXC configuration and the instance's Android
        userdata ({file}`<workDirectory>/data`) all live here, so this is what
        decides which instance you are talking to. Changing it makes Android
        start from an empty userdata directory.
      '';
    };
    instance = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Optional named Miodroid instance.";
    };
    session.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Start the Miodroid session, the per-user daemon that owns
        `id.miodro.Session` and connects Android to the Wayland and
        PulseAudio sockets. Without it the container runs but no Android
        app can be launched.
      '';
    };
    hostHelperService = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      defaultText = lib.literalExpression "null";
      description = ''
        NixOS system service that prepares host devices for rootless
        Miodroid, if the host mounts binderfs for its containers
        (`virtualisation.miodroid-rootless.hostBinderfs` on the host). Leave
        null when the container mounts its own binderfs, which is the
        default.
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
        image: `grow` copies and enlarges the OTA images and mounts them
        read-write, `overlay` mounts them read-only and puts a fuse-overlayfs
        overlay on top for the writes.

        This has to match `virtualisation.miodroid-rootless.imageStrategy` on
        the host, because this is the unit that starts the container.
      '';
    };
    nvidia = {
      enable = lib.mkEnableOption "Shiro836/waydroid-nvidia GPU acceleration for rootless Miodroid (Android 13 x86_64)";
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
          NVIDIA driver mode (`nvidia-prolapse`, `glibc-shim`, or `venus`).
          Run `miodroid-nvidia-setup` as your user once after login (and after
          NVIDIA driver updates) to gate and stage the selected mode.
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
        description = "Use the mode's own GLES driver instead of ANGLE (`on` or `off`).";
      };
      refreshRate = lib.mkOption {
        type = lib.types.nullOr lib.types.ints.positive;
        default = null;
        description = "Override display refresh rate reported by hwcomposer in Hz.";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    warnings = [ wipWarning ];
    assertions = [
      {
        assertion = cfg.instance == null || builtins.match "[a-zA-Z0-9_]{1,48}" cfg.instance != null;
        message = "Miodroid instance names must contain 1-48 letters, digits, or underscores.";
      }
      {
        assertion = !cfg.nvidia.enable || pkgs.stdenv.hostPlatform.isx86_64;
        message = "Miodroid NVIDIA acceleration (Shiro836/waydroid-nvidia v0.2.0) is only supported on x86_64-linux.";
      }
      {
        assertion = !cfg.nvidia.enable || (cfg.package.passthru.withNvidia or false);
        message = "Miodroid NVIDIA acceleration requires a package built with `withNvidia = true` (e.g. `pkgs.miodroid-nvidia`).";
      }
      {
        assertion = !(cfg.nvidia.enable && cfg.nvidia.mode == "venus" && cfg.nvidia.nativeGl == "on");
        message = "Miodroid NVIDIA `venus` mode uses ANGLE on Venus and has no native GLES driver; set `nvidia.nativeGl = \"off\"` or `null`.";
      }
    ];

    home.packages = [ rootlessCli ];

    systemd.user.services.miodroid-venus = lib.mkIf wantVenus {
      Unit = {
        Description = "Venus vtest render server for Rootless Miodroid NVIDIA";
        PartOf = [ "graphical-session.target" ];
      };
      Service = {
        Type = "simple";
        RuntimeDirectory = "miodroid-venus";
        RuntimeDirectoryMode = "0700";
        ExecStart = "${cfg.package}/lib/miodroid-nvidia/virgl_test_server --venus --multi-clients --socket-path %t/miodroid-venus/venus.sock";
        Environment = [
          "RENDER_SERVER_EXEC_PATH=${cfg.package}/lib/miodroid-nvidia/virgl_render_server"
          "LD_LIBRARY_PATH=${cfg.package}/lib/miodroid-nvidia:${pkgs.vulkan-loader}/lib:/run/opengl-driver/lib"
        ];
        Restart = "on-failure";
        RestartSec = 1;
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };

    systemd.user.services.miodroid-container = {
      Unit = {
        Description = "Experimental Rootless Miodroid Container";
        After = [ "graphical-session.target" ];
        PartOf = [ "graphical-session.target" ];
      };
      Service = {
        ExecStartPre =
          lib.optional (
            cfg.hostHelperService != null
          ) "${pkgs.systemd}/bin/systemctl --system is-active --quiet ${cfg.hostHelperService}"
          ++ lib.optional (cfg.imagePackage != null) (toString ensureInitialized)
          ++ lib.optional cfg.nvidia.enable (toString verifyNvidiaActive);
        ExecStart = "${cfg.package}/bin/miodroid container start";
        Environment = env;
        Restart = "on-failure";
        Delegate = true;
        Type = "dbus";
        BusName = busName;
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };

    systemd.user.services.miodroid-session = lib.mkIf cfg.session.enable {
      Unit = {
        Description = "Experimental Rootless Miodroid Session";
        Requires = [ "miodroid-container.service" ] ++ lib.optional wantVenus "miodroid-venus.service";
        After = [
          "miodroid-container.service"
          "graphical-session.target"
        ]
        ++ lib.optional wantVenus "miodroid-venus.service";
        PartOf = [ "graphical-session.target" ];
        ConditionPathExists = "${cfg.workDirectory}/miodroid.cfg";
      };
      Service = {
        ExecStart = "${cfg.package}/bin/miodroid session start";
        Environment = env;
        Restart = "on-failure";
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };
  };
}
