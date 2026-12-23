{
  lib,
  config,
  ...
}: let
  cfg = config.services.nje-ii;
  peers = lib.unique (map (line: line.addr) cfg.lines);
in {
  config = lib.mkIf cfg.openFirewall {
    networking.firewall =
      if config.networking.nftables.enable
      then {
        extraInputRules = lib.optionalString (peers != []) ''
          ip saddr { ${lib.concatStringsSep ", " peers} } tcp dport 175 accept comment "NJE peers"
        '';
      }
      else {
        extraCommands =
          lib.concatMapStringsSep "\n"
          (peer: "iptables -A nixos-fw -s ${peer} -p tcp --dport 175 -j nixos-fw-accept")
          peers;
      };
  };
}
