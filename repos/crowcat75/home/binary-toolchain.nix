{
  config ? { },
  pkgs,
  lib,
  ...
}:
let
  inherit (import ../. { inherit pkgs; }) r2dec r2ghidra;
  cfg = config.crowcat.toolchains.binary or { };
  r2PluginDir = "lib/radare2/${pkgs.radare2.version}";

  imhexSoftware = pkgs.symlinkJoin {
    name = "imhex-software";
    paths = [ pkgs.imhex ];
    nativeBuildInputs = [ pkgs.makeWrapper ];

    postBuild = ''
      wrapProgram "$out/bin/imhex" \
        --set LIBGL_ALWAYS_SOFTWARE 1 \
        --set GALLIUM_DRIVER llvmpipe
    '';
  };
in
{
  imports = [
    {
      options.crowcat.toolchains.binary = {
        softwareRendering = lib.mkEnableOption "software rendering for ImHex only";
        managePlugins = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Install the radare2 plugins and x86 SLEIGH files under XDG data.";
        };
      };
    }
  ];

  home.packages = with pkgs; [
    # Binary analysis
    radare2
    bloaty

    # Hex editors
    hexyl
    (if cfg.softwareRendering or false then imhexSoftware else imhex)
    ghex

    # ELF analysis and manipulation
    patchelf
    pax-utils
  ];

  xdg.dataFile = lib.mkIf cfg.managePlugins {
    "radare2/plugins/libcore_pdd.so".source = "${r2dec}/${r2PluginDir}/libcore_pdd.so";
    "radare2/plugins/libcore_r2ghidra.so".source = "${r2ghidra}/${r2PluginDir}/libcore_r2ghidra.so";
    "radare2/plugins/r2ghidra_sleigh".source = "${r2ghidra}/${r2PluginDir}/r2ghidra_sleigh";
  };
}
