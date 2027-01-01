{
  pkgs,
  nixosModules,
  packages,
}:
{
  anemoi = pkgs.testers.runNixOSTest {
    imports = [ ./anemoi.nix ];
    nodes.machine.imports = [ nixosModules.anemoi ];
  };
  cascade = pkgs.testers.runNixOSTest {
    imports = [ ./cascade.nix ];
    nodes.machine = {
      imports = [ nixosModules.cascade ];
      services.cascade.package = packages.cascade;
    };
  };
  keylime = pkgs.testers.runNixOSTest {
    imports = [ ./keylime.nix ];
    node.specialArgs = {
      inherit (packages) rust-keylime;
    };
    nodes.machine = {
      imports = [ nixosModules.keylime ];
      services.keylime.package = packages.keylime;
    };
  };
  dell-command-monitor = pkgs.testers.runNixOSTest {
    imports = [ ./dell-command-monitor.nix ];
    nodes.machine = {
      imports = [ nixosModules.dell-command-monitor ];
      services.dell-command-monitor.package = packages.dell-command-monitor;
    };
  };
  mxc-bwrap = pkgs.testers.runNixOSTest {
    imports = [ ./mxc-bwrap.nix ];
    node.specialArgs = {
      inherit (packages) mxc;
    };
  };
  mxc-lxc = pkgs.testers.runNixOSTest {
    imports = [ ./mxc-lxc.nix ];
    node.specialArgs = {
      inherit (packages) mxc;
    };
  };
  credentialsd = pkgs.testers.runNixOSTest {
    imports = [ ./credentialsd.nix ];
    nodes.machine = {
      imports = [ nixosModules.credentialsd ];
    };
  };
  tpm2cd = pkgs.testers.runNixOSTest {
    imports = [ ./tpm2cd.nix ];
    nodes.machine = {
      imports = [ nixosModules.tpm2cd ];
    };
  };
  ublksrv = pkgs.testers.runNixOSTest {
    imports = [ ./ublksrv.nix ];
    nodes = {
      open = {
        imports = [ nixosModules.ublksrv ];
        programs.ublksrv.package = packages.ublksrv;
      };
      restricted = {
        imports = [ nixosModules.ublksrv ];
        programs.ublksrv.package = packages.ublksrv;
      };
    };
  };
  libpathrs = pkgs.testers.runNixOSTest {
    imports = [ ./libpathrs.nix ];
    _module.args = {
      inherit (packages) libpathrs;
    };
  };
  debspawn = pkgs.testers.runNixOSTest {
    imports = [ ./debspawn.nix ];
    nodes.machine.imports = [ nixosModules.debspawn ];
    _module.args = {
      inherit (packages) debspawn;
    };
  };
  tcl-syslog = pkgs.testers.runNixOSTest {
    imports = [ ./tcl-syslog.nix ];
    _module.args = {
      inherit (pkgs) tcl9Packages;
      inherit (packages.tcl9Packages) tcl-syslog;
    };
  };
  ublksrv-upstream = pkgs.testers.runNixOSTest {
    imports = [ ./ublksrv-upstream.nix ];
    _module.args = {
      inherit (packages) ublksrv;
    };
  };
  exec0 = pkgs.testers.runNixOSTest {
    imports = [ ./exec0.nix ];
    _module.args = {
      inherit (packages) exec0;
    };
  };
  landstrip = pkgs.testers.runNixOSTest {
    imports = [ ./landstrip.nix ];
    _module.args = {
      inherit (packages) landstrip;
    };
  };
}
