{
  pkgs,
  lib,
  ...
}:

let
  inherit (pkgs) stdenv;

in
{
  home = {
    file = {
      ".lv2".source = "${pkgs.neural-amp-modeler-lv2}/lib/lv2";
      ".vst3".source = lib.optionals stdenv.hostPlatform.isLinux (
        pkgs.symlinkJoin {
          name = "vst3Plugins";
          paths =
            with pkgs;
            map (p: p + "/lib/vst3") [
              "${dragonfly-reverb}"
              "${tal-chorus-lx}"
            ];
        }
      );
    };
    packages = with pkgs; [
      ardour
      reaper
    ];
  };
}
