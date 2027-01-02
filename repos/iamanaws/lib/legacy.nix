{
  pkgs,
  hostUtils,
}:

{
  # Keep VM tests opt-in, outside the regular CI checks.
  tests.nixos.services.wifi-recovery = pkgs.testers.runNixOSTest {
    imports = [ ../checks/integration/wifi-recovery.nix ];
    _module.args.nixosModules = hostUtils.nixosModules;
    node.specialArgs = { inherit (hostUtils) modules; };
  };

  beta = throw "π rolled back to alpha.";
  charles = throw "the last blue chip.";
  daedalus = throw "the labyrinth is empty.";
  frank = throw "nobody in the cockpit.";
}
