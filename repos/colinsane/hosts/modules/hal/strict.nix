{ config, lib, ... }:
let
  cfg = config.sane.hal.strict;
in
{
  options = {
    sane.hal.strict.enable =
      (lib.mkEnableOption "tweaks required on a strictDepsByDefault = true system")
      // {
        default = config.nixpkgs.config.strictDepsByDefault or false;
      };
  };

  config = lib.mkIf cfg.enable {
    sane.programs.alsa-utils.enableFor = {
      # 2026-01-31: blocked on ? -> ... -> gdb
      system = false;
      user.colin = false;
    };
    sane.programs.fftest.enableFor = {
      # 2026-01-31
      system = false;
      user.colin = false;
    };
    sane.programs.gdb.enableFor = {
      # 2026-01-31
      system = false;
      user.colin = false;
    };
    sane.programs.firefox.config.addons.browserpass-extension.enable = false; # blocked on `mkYarnModules`
    sane.programs.marksman.enableFor = {
      # blocked on dotnet-sdk
      system = false;
      user.colin = false;
    };
    sane.programs.nix-tree.enableFor = {
      # blocked on text-zipper
      system = false;
      user.colin = false;
    };
    sane.programs."sane-wipe".enableFor.user.colin = false; # 2026-01-31: blocked on libsecret
    sane.programs.valgrind.enableFor = {
      # 2026-01-31
      system = false;
      user.colin = false;
    };
  };
}
