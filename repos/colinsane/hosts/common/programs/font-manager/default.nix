{ pkgs, ... }:
{
  sane.programs.font-manager = {
    buildCost = 1;
    sandbox.mesaCacheDir = ".cache/font-manager/mesa";
    sandbox.whitelistWayland = true;
    packageUnwrapped = pkgs.rmDbusServicesInPlace (
      pkgs.font-manager.override {
        # build without the "Google Fonts" integration feature, to save closure / avoid webkitgtk_4_0
        withWebkit = false;
      }
    );
  };
}
