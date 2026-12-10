{
  flake.modules.nixos.chrony =
    { config, ... }:
    {
      networking.timeServers =
        if config.data.node.${config.networking.hostName}.censor then
          [
            "ntp1.aliyun.com"
            "240e:982:13a3:f700:70c6:e4fd:a208:19d3"
            "edu.ntp.org.cn"
            "2001:250:380a:5::10"
          ]
        else
          [
            "162.159.200.1"
            "162.159.200.123"
            "2606:4700:f1::1"
            "2606:4700:f1::123"
            "ntp.nict.jp"
          ];

      services.chrony = {
        enable = true;
        extraConfig = ''
          makestep 1.0 3
        '';
      };

      # chronyd is ready, and time-sync.target reached, before the first NTP
      # sample arrives. Units that cannot start on a wrong clock order
      # themselves after this one. It gives up after about a minute, so use
      # `wants` where starting late beats not starting.
      systemd.services.chrony-wait = {
        description = "Wait for chrony to synchronize the system clock";
        requires = [ "chronyd.service" ];
        after = [ "chronyd.service" ];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          DynamicUser = true;
          TimeoutStartSec = "90s";
          # 60 tries, at most 1s of remaining correction, any skew, 1s apart.
          ExecStart = "${config.services.chrony.package}/bin/chronyc -h 127.0.0.1,::1 waitsync 60 1 0 1";
        };
      };
    };
}
