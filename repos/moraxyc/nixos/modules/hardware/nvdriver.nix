{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.hardware.nvdriver;
  package = cfg.package.override { kernel = config.boot.kernelPackages.kernel; };

  formatParamValue =
    value:
    if lib.isBool value then
      if value then "1" else "0"
    else if lib.isInt value then
      toString value
    else
      ''"${lib.escape [ "\\" "\"" ] value}"'';

  formatOptions =
    modName: params:
    let
      filtered = lib.filterAttrs (_: v: v != null) params;
      rendered = lib.mapAttrsToList (k: v: "${k}=${formatParamValue v}") filtered;
    in
    lib.optionalString (rendered != [ ]) "options ${modName} ${lib.concatStringsSep " " rendered}\n";
in
{
  meta.maintainers = with lib.maintainers; [ moraxyc ];

  options.hardware.nvdriver = {
    enable = lib.mkEnableOption "nvdriver (nvidia_rs) clean-room Rust NVIDIA kernel driver";

    package = lib.mkPackageOption pkgs "nvdriver" { };

    uvmBridge.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Whether to load `nvidia_rs_uvm_bridge`, which exports `nvUvmInterface*`
        symbols for stock `nvidia-uvm.ko`.
      '';
    };

    modesetBridge.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Whether to load `nvidia_rs_modeset_bridge`, which exports
        `nvidia_get_rm_ops` for stock `nvidia-modeset.ko` / `nvidia-drm.ko`.
      '';
    };

    firmware.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Whether to add the unfree NVIDIA firmware `nvidia_rs` loads: GSP-RM
        images for Turing and newer, and pre-GSP packs for Maxwell, Pascal and
        Volta. Requires `nixpkgs.config.nvidia.acceptLicense = true`.
      '';
    };

    userspace.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Whether to install the unfree NVIDIA userspace (CUDA, NVML,
        `nvidia-smi`) of the release `nvidia_rs` reports itself as.
        Requires `nixpkgs.config.nvidia.acceptLicense = true`.
      '';
    };

    blacklistNouveau = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Whether to add `nouveau` to {option}`boot.blacklistedKernelModules` so it
        does not bind NVIDIA GPUs before `nvidia_rs`.
      '';
    };

    settings = lib.mkOption {
      type = lib.types.submodule {
        freeformType =
          with lib.types;
          attrsOf (
            nullOr (oneOf [
              bool
              int
              str
            ])
          );

        options = {
          pci_target = lib.mkOption {
            type = with lib.types; nullOr str;
            default = null;
            example = "0000:b3:00.0";
            description = ''
              Explicit PCI BDF, comma-separated BDF list, or `"*"` for GPU
              ownership and bring-up (`""` disables device binding).
              `null` keeps the module default `"*"`.
            '';
          };

          runtime_engines = lib.mkOption {
            type = with lib.types; nullOr bool;
            default = null;
            description = ''
              Keep GPU engines live across RM API and UVM sessions.
              `null` keeps the module default `true`.
            '';
          };
        };
      };
      default = { };
      description = ''
        Module parameters passed to `nvidia_rs` via `modprobe.d`.
        Supports booleans (rendered as `1`/`0`), integers, and strings.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = !config.hardware.nvidia.enabled;
        message = "hardware.nvdriver replaces the NVIDIA kernel driver; disable hardware.nvidia.";
      }
    ];

    boot.extraModulePackages = [ package ];

    boot.kernelModules = [
      "nvidia_rs"
    ]
    ++ lib.optional cfg.uvmBridge.enable "nvidia_rs_uvm_bridge"
    ++ lib.optional cfg.modesetBridge.enable "nvidia_rs_modeset_bridge";

    boot.blacklistedKernelModules = lib.mkIf cfg.blacklistNouveau [ "nouveau" ];

    boot.extraModprobeConfig = formatOptions "nvidia_rs" cfg.settings;

    # Expose the nvidia_rs nodes under the names NVIDIA userspace opens.
    services.udev.extraRules = ''
      KERNEL=="nvidia-rs-rmapi-ctl", MODE="0666", SYMLINK+="nvidiactl"
      KERNEL=="nvidia-rs-uvm", MODE="0666", SYMLINK+="nvidia-uvm"
      KERNEL=="nvidia-rs-modeset", MODE="0666", SYMLINK+="nvidia-modeset"
      KERNEL=="nvidia-rs-rmapi-gpu[0-9]*", MODE="0666", SYMLINK+="nvidia%n"
    '';

    hardware.firmware = lib.mkIf cfg.firmware.enable [
      package.driver.firmware
      package.firmware
    ];

    hardware.graphics = lib.mkIf cfg.userspace.enable {
      enable = lib.mkDefault true;
      extraPackages = [ package.driver.out ];
      extraPackages32 = [ package.driver.lib32 ];
    };

    environment.systemPackages = lib.mkIf cfg.userspace.enable [ package.driver.bin ];
  };
}
