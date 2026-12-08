{ ... }: {
  vacuBuilds.osc8-links = {
    checkName = "osc8-links";
    multiSystem = false;
  };
  perSystem = { pkgs, ... }: {
    vacuBuildDerivations.osc8-links = pkgs.callPackage ../tests/osc8-links { };
  };
}
