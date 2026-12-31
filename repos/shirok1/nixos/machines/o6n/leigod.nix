{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:

let
  hostTools = pkgs.callPackage ../leigod/host/package.nix { };
in
{
  imports = [ inputs.microvm.nixosModules.host ];
  system.build.leigodHost = hostTools;
  environment.systemPackages = [ hostTools ];

  microvm.vms.leigod = {
    evaluatedConfig = inputs.self.nixosConfigurations.leigod;
    restartIfChanged = true;
  };

  # The default 0775 lets the kvm group write beside the root console socket.
  systemd.tmpfiles.settings."10-microvm"."${config.microvm.stateDir}/leigod".d.mode =
    lib.mkForce "0700";

  # The official helper creates vm0; only its parent must already exist.
  systemd.services."microvm-macvtap-interfaces@leigod" = {
    requires = [ "sys-subsystem-net-devices-bond0.device" ];
    wants = [ "network-online.target" ];
    after = [
      "sys-subsystem-net-devices-bond0.device"
      "network-online.target"
    ];
    overrideStrategy = "asDropin";
  };

  systemd.services."microvm@leigod".serviceConfig = {
    UMask = "0077";
    Restart = "on-failure";
    TimeoutStopSec = 90;
    ExecStartPost = lib.mkAfter [
      "${hostTools}/libexec/leigod-pin-vcpus $MAINPID"
    ];
  };
}
