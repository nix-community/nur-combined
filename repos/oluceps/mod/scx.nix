{

  flake.modules.nixos.scx =
    {
      pkgs,
      ...
    }:
    {

      services.scx-loader = {
        enable = true;
        schedsPackages = [ pkgs.scx.full ];
        config = {
          default_sched = "scx_pandemonium";
          default_mode = "Auto";
        };
      };

    };
}
