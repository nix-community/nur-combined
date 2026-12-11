{ config, lib, ... }:

let
  inherit (lib) mkEnableOption mkIf mkOrder;
  cfg = config.abszero.programs.nushell;
in

{
  options.abszero.programs.nushell.enable = mkEnableOption "a new type of shell";

  config.programs = mkIf cfg.enable {
    foot.settings.main.shell = "nu";
    ghostty.settings.command = "nu";

    nushell = {
      enable = true;

      shellAliases = {
        "..." = "cd ../..";
        "...." = "cd ../../..";
        ani = "ani-cli";
        c = "clear";
        cat = "bat";
        f = "fastfetch";
        lns = "ln -s";
      };

      # https://www.nushell.sh/book/configuration.html
      # https://github.com/amtoine/nushell/blob/main/crates/nu-utils/src/sample_config/default_config.nu
      configFile.text = ''
        $env.config = {
          show_banner: false
          edit_mode: helix
          cursor_shape: {
            helix_normal: block
            helix_insert: blink_line
            helix_select: block
          }
          use_kitty_protocol: true
        }

        $env.PROMPT_INDICATOR_VI_NORMAL = ""
        $env.PROMPT_INDICATOR_VI_INSERT = ""
      '';
    };
  };
}
