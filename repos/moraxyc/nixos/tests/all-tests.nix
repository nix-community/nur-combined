{
  callPackage,
  ...
}:

{
  # keep-sorted start case=no numeric=yes
  airtrail = callPackage ./airtrail.nix { };
  antigravity-claude-proxy = callPackage ./antigravity-claude-proxy.nix { };
  artex = callPackage ./artex.nix { };
  crossdesk = callPackage ./crossdesk.nix { };
  crossdesk-server = callPackage ./crossdesk-server.nix { };
  dell-idrac-fan-controller = callPackage ./dell-idrac-fan-controller.nix { };
  github-issue-sync-bot = callPackage ./github-issue-sync-bot.nix { };
  nvdriver = callPackage ./nvdriver.nix { };
  peerbanhelper = callPackage ./peerbanhelper.nix { };
  remote-pi-relay = callPackage ./remote-pi-relay.nix { };
  tokenrouter = callPackage ./tokenrouter.nix { };
  ztnet = callPackage ./ztnet.nix { };
  # keep-sorted end
}
