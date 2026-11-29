{ config, lib, ... }:
{
  sane.programs.sane-vpn = {
    fs = lib.foldl' (
      acc: vpn:
      let
        vpnCfg = config.sane.vpn."${vpn}";
      in
      acc
      // {
        ".config/sane-vpn/vpns/${vpn}".symlink.text = ''
          id=${toString vpnCfg.id}
          fwmark=${toString vpnCfg.fwmark}
          priorityMain=${toString vpnCfg.priorityMain}
          priorityFwMark=${toString vpnCfg.priorityFwMark}
          addrV4=${vpnCfg.addrV4}
          name=${vpnCfg.name}
          dns=(${lib.concatStringsSep " " vpnCfg.dns})
        '';
      }
      // (lib.optionalAttrs vpnCfg.isDefault {
        ".config/sane-vpn/default".symlink.text = vpn;
      })
    ) { } (builtins.attrNames config.sane.vpn);
    sandbox.enable = false; # `sane-vpn do ...` wraps arbitrary commands; can't sandbox
    # sandbox.method = "bunpen";
    # sandbox.net = "all";
    # sandbox.capabilities = [ "net_admin" ];
    # sandbox.extraHomePaths = [ ".config/sane-vpn" ];
    suggestedPrograms = [
      "gnugrep"
      "gnused"
      "iproute2"
      "nmcli"
      "sane-ip-check"
    ];
  };
}
