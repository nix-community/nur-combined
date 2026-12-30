# PSF Nova as the font of the virtual consoles.
{
  pkgs,
  lib,
  config,
  ...
}:
let
  cfg = config.console.psfnova;

  psfnova = pkgs.callPackage ../../pkgs/psfnova { };
in
{
  options.console.psfnova = {
    enable = lib.mkEnableOption ''
      the PSF Nova font on the virtual consoles. An explicit
      {option}`console.font` takes precedence'';

    size = lib.mkOption {
      type = lib.types.enum [
        "8x16"
        "16x32"
      ];
      default = "8x16";
      description = "Size of the characters, in pixels.";
    };

    preset = lib.mkOption {
      type = lib.types.enum psfnova.presets;
      default = "cp437";
      example = "pan_latin";
      description = ''
        Set of characters to start from. All presets include ASCII.
      '';
    };

    charsets = lib.mkOption {
      type = lib.types.listOf (lib.types.enum psfnova.charsets);
      default = [ ];
      example = [
        "iso-8859-15"
        "powerline"
      ];
      description = "Charsets to add to the preset.";
    };

    characters = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [
        "≠"
        "U+FFFD"
        "αβγ"
      ];
      description = ''
        Characters to add to the preset, either as they are or by their
        codepoints. A string can have several characters, but only one
        codepoint.
      '';
    };

    font = lib.mkOption {
      type = lib.types.package;
      readOnly = true;
      default = pkgs.callPackage ../../pkgs/psfnova/font.nix {
        inherit psfnova;
        inherit (cfg)
          size
          preset
          charsets
          characters
          ;
      };
      defaultText = lib.literalMD "font built from the other options";
      description = ''
        The resulting font file. It is only built if something uses it.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    console.font = lib.mkDefault "${cfg.font}";
  };
}
