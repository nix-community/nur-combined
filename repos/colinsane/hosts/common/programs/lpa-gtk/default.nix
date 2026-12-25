{ ... }:
{
  sane.programs.lpa-gtk = {
    buildCost = 1;
    sandbox.extraPaths = [
      "/run/pcscd" # so `lpac` can communicate with its daemon
    ];
    sandbox.whitelistWayland = true;
    sandbox.mesaCacheDir = ".cache/eu.lucaweiss.lpa_gtk/mesa";
    suggestedPrograms = [ "lpac" ];
  };
}
