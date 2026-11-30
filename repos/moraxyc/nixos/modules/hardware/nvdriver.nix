{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.hardware.nvdriver;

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
            default = "*";
            example = "0000:b3:00.0";
            description = ''
              Explicit PCI BDF, comma-separated BDF list, or `"*"` for GPU
              ownership and bring-up (`""` disables device binding).
            '';
          };

          runtime_engines = lib.mkOption {
            type = with lib.types; nullOr bool;
            default = true;
            description = ''
              Keep GPU engines live across RM API and UVM sessions.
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
    boot.extraModulePackages = [
      (cfg.package.override { kernel = config.boot.kernelPackages.kernel; })
    ];

    boot.kernelModules = [
      "nvidia_rs"
    ]
    ++ lib.optional cfg.uvmBridge.enable "nvidia_rs_uvm_bridge"
    ++ lib.optional cfg.modesetBridge.enable "nvidia_rs_modeset_bridge";

    boot.blacklistedKernelModules = lib.mkIf cfg.blacklistNouveau [ "nouveau" ];

    boot.extraModprobeConfig = formatOptions "nvidia_rs" cfg.settings;
  };
}
