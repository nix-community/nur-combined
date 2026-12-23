{
  lib,
  pkgs,
  config,
  vacuModules,
  ...
}:
{
  imports = [ vacuModules.vacuvmGuest ];

  vacu.systemKind = "server";

  services.openssh.enable = true;

  boot.binfmt.emulatedSystems = [ "aarch64-linux" ];

  users.users.agent = {
    isNormalUser = true;
    extraGroups = [ "wheel" ];
    openssh.authorizedKeys.keys = lib.attrValues config.vacu.ssh.authorizedKeys;
  };

  vacuvmGuest.ipv6Gateway = "2602:fce8:106:10::1";

  vacu.packages = {
    # upstream wrapper exports alsa-lib in LD_LIBRARY_PATH (for voice mode), which leaks into every tool shell
    claude-code.enable = true;
    claude-code.package = pkgs.claude-code.overrideAttrs (old: {
      postFixup = (old.postFixup or "") + ''
        sed -i '/LD_LIBRARY_PATH/d' $out/bin/claude
      '';
    });
    codex.enable = true;
    pi-bridged.enable = true;
    paper-claude-switch.enable = true;
  };

  systemd.user.services.paper-claude-switch-auto = {
    description = "switch claude accounts before hitting usage limits";
    wantedBy = [ "default.target" ];
    unitConfig.ConditionUser = "agent";
    serviceConfig = {
      ExecStart = "${lib.getExe pkgs.paper-claude-switch} --color never auto";
      # exits until the live login is saved with `paper-claude-switch login`
      Restart = "always";
      RestartSec = "5min";
    };
  };

  vacu.git.enable = true;

  vacu.agentsMd = {
    enable = true;
    contents = ''
      ## this file

      this file is generated from the nixos config for this machine. you are not allowed to edit it, but making PRs against nix-stuff that will change it is fine

      ## general info

      ${
        {
          vacu-agent-vm = ''me/us = shelvacu, I'm your operator. Sometimes things say "us" because they were written to be used in multiple places'';
          savm = "your operators are shelvacu (aka shelly, @s:sv.mt) and javi (aka java, java-coffee, @javacoffee:matrix.org)";
        }
        .${config.vacu.hostName}
      }

      you're on nixos, you have sudo, this VM is just for you

      the config for this machine is in `git+https://git.uninsane.org/shelvacu/nix-stuff#${config.vacu.hostName}`

      api keys and other auth data available in ~/auth-data.toml

      when asking you to debug something, you usually don't have access to the machine in question

      ## prose style

      please keep your commit messages, code comments, and PR descriptions/comments short and to the point.

      comments should not be used as notes, use `agent-doc` or memories instead.

      comments are not for convincing the reviewer the code is good, use the PR description instead

      comments should be written (or not written) assuming the reader is generally familiar with the code, environment, and goals of the project.

      a comment is a good idea when the "obvious" solution is actually a bad idea

      ## worktrees

      when a change is requested, please use a worktree by default.

      put it inside the repo, or in a temp dir, not next to the repo. Ex: repo is cloned at `~/dev/fooproject`, and the branch is called `bar`. The worktree path should be `~/dev/fooproject/wt/patch-bar` (`~/dev/fooproject/.claude/worktrees/bar` and similar also acceptable) or in `/tmp`. The path should not be `~/dev/fooproject-bar`.

      ## accessing sites

      When asked to look at a specific URL, don't give up after the first fetch. If blocked, try using a headless browser instance. As you are acting on my behalf, you may click "I am not a robot" and please do the captchas to the best of your ability. When using a headless browser go slowly, probably a little slower then the median internet user.

      These are sites that are known to block WebFetch/curl. You should skip that step and use a headless browser:

      - ebay.com (use the API instead)
      - newgrounds.com (uploads.ungrounded.net should be fine)
      - amazon (amazon.com, amazon.ca, amazon.co.uk, ...)
      - aliexpress (aliexpress.com, aliexpress.us; you may need an account to see prices that aren't limited to first-time-buyers)
      - keh.com
    '';
  };
}
