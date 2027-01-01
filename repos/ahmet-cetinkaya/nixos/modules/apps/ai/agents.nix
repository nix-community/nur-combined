{
  inputs,
  pkgs,
  ...
}: {
  environment.systemPackages = with pkgs; [
    inputs.office-harness.packages.${stdenv.hostPlatform.system}.default
    opencode
    claude-code
    mempalace
    munder-difflin-bin
    herdr-desktop
    pkgs.nur.repos.mzwing.codegraph
  ];

  # The sandbox hardening is rolled back; only the managed settings below remain.
  # The hardened version is in .local/backups/pre-sandbox-removal-20261005/agents.nix.

  # Managed settings outrank the per-agent `--settings` file that Munder Difflin
  # regenerates on every spawn, so they are the only durable place to override it.
  # Without this, the hive gauge replaces ccstatusline and `gh` runs inside the
  # Claude Code Bash sandbox (no keyring access).
  environment.etc."claude-code/managed-settings.json".text = builtins.toJSON {
    statusLine = {
      type = "command";
      command = "bunx -y ccstatusline@2.2.34";
      padding = 0;
      refreshInterval = 10;
    };
    sandbox.excludedCommands = ["gh"];
  };

  home-manager.sharedModules = [
    ({config, ...}: {
      home.file.".agent-ctrl".source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/Configs/agent-ctrl";

      # KDE launches Munder Difflin as a transient `app-munder\x2ddifflin@<id>.service`.
      # With the default OOMPolicy=stop, the kernel killing one runaway agent child
      # (e.g. `flutter_tester` at 13 GB) stops the whole app, so keep it alive when a
      # child is killed. No MemoryHigh/MemorySwapMax: with swap capped, reaching
      # MemoryHigh throttles every process in the unit and the app freezes at 100% CPU.
      xdg.configFile."systemd/user/app-munder\\x2ddifflin@.service.d/memory.conf".text = ''
        [Service]
        OOMPolicy=continue
        MemoryMax=20G
      '';
    })
  ];
}
