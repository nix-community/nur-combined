{
  config,
  lib,
  ...
}:
let
  cfg = config.nixcfg.security;
in
{
  options.nixcfg.security.enable = lib.mkEnableOption "security defaults";

  config = lib.mkIf cfg.enable { };
}
