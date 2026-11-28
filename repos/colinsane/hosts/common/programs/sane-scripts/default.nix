{
  config,
  lib,
  pkgs,
  ...
}:
{
  sane.programs = {
    "sane-bt-add".sandbox = {
      method = "bunpen";
      autodetectCliPaths = "existing"; # for adding a .torrent from disk
      net = "clearnet";
      # TODO: migrate `transmission_passwd` to `secrets` api
      extraPaths = [ "/run/secrets/transmission_passwd" ];
    };

    "sane-bt-rm".sandbox = {
      method = "bunpen";
      net = "clearnet";
      # TODO: migrate `transmission_passwd` to `secrets` api
      extraPaths = [ "/run/secrets/transmission_passwd" ];
    };

    "sane-bt-search".sandbox = {
      method = "bunpen";
      net = "clearnet";
      # TODO: migrate `jackett_apikey` to `secrets` api
      extraPaths = [ "/run/secrets/jackett_apikey" ];
    };

    "sane-bt-show".sandbox = {
      method = "bunpen";
      net = "clearnet";
      # TODO: migrate `transmission_passwd` to `secrets` api
      extraPaths = [ "/run/secrets/transmission_passwd" ];
    };

    # the idea of this script is to `cd` into a fresh clone...
    # but that's an ephemeral operation that would be lost when the sandbox closes.

    "sane-clone".packageUnwrapped =
      (pkgs.sane-clone.override {
        nix = config.sane.programs.nix.packageUnwrapped;
      }).overrideAttrs
        {
          dontCheckPackageConsistency = true;
        };
    "sane-clone".sandbox.method = null; # TODO: sandbox

    "sane-date-set".sandbox = {
      method = "bunpen";
      whitelistSystemctl = true;
      # TODO: with the right polkit integration, wouldn't need superuser privs
      capabilities = [
        "sys_admin"
      ];
      tryKeepUsers = true;
    };

    "sane-dev-cargo-loop".sandbox = {
      net = "clearnet";
      whitelistPwd = true;
      extraHomePaths = [
        # a build script can do a lot... but a well-written one will be confined
        # to XDG dirs and the local dir, and maybe the internet for fetching dependencies.
        ".cache"
        ".config"
        ".local"
      ];
    };

    "sane-profile".sandbox = {
      # should maybe be unconfined instead, since it runs a user program?
      autodetectCliPaths = "existing";
      extraPaths = [
        "/tmp"
      ];
    };

    "sane-find-dotfiles".sandbox = {
      method = "bunpen";
      extraHomePaths = [
        "/"
        ".persist/ephemeral"
        ".persist/plaintext"
      ];
    };

    "sane-ip-check".sandbox = {
      method = "bunpen";
      net = "all";
    };

    "sane-ip-port-forward" = { };

    "sane-private-do".sandbox = {
      # because `mount` is a cap_sys_admin syscall, there's no great way to mount stuff dynamically like this.
      # instead, we put ourselves in a mount namespace, do the mount, and drop into a shell or run a command.
      # this actually has an OK side effect, that the mount isn't shared, and so we avoid contention/interleaving that would cause the ending `umount` to fail.
      # cap_sys_admin is needed to mount stuff.
      # ordinarily /run/wrappers/bin/mount would do that via setuid, but sandboxes have no_new_privs by default.
      capabilities = [ "sys_admin" ];
      # `sane-private-do` acts as a launcher, so give it access to anything it could possibly need.
      # (crucially, that includes the backing store)
      net = "all";
      extraPaths = [ "/" ];
    };

    "sane-private-unlock" = {
      suggestedPrograms = [ "systemctl" ];
      sandbox.extraPaths = [ "/run/gocryptfs" ];
      sandbox.whitelistSystemctl = true;
      fs.".profile".symlink.text = ''
        sessionCommands+=('sane-private-unlock')
      '';
    };

    "sane-reclaim-boot-space".sandbox = {
      method = "bunpen";
      extraPaths = [ "/boot" ];
    };

    "sane-rcp".sandbox.enable = false; # it's just a thin wrapper around rsync, which is already sandboxed
    # but make sure rsync is always on PATH, so that we actually do get sandboxing :)
    "sane-rcp".suggestedPrograms = [ "rsync" ];

    "sane-reboot".sandbox = {
      method = "bunpen";
      whitelistSystemctl = true;
      capabilities = [
        "sys_admin"
      ];
      tryKeepUsers = true; # allow `sudo sane-reboot`, for the case where the service manager is unreachable
    };

    "sane-reclaim-disk-space".packageUnwrapped =
      (pkgs.sane-reclaim-disk-space.override {
        nix = config.sane.programs.nix.packageUnwrapped;
      }).overrideAttrs
        {
          dontCheckPackageConsistency = true;
        };
    "sane-reclaim-disk-space".sandbox = {
      method = "bunpen";
      extraPaths = [ "/nix/var/nix" ];
      capabilities = [
        "dac_override" # some packages have files which aren't `w`
        "sys_admin" # for it to remount /nix/store
      ];
      tryKeepUsers = true;
    };

    "sane-secrets-dump".sandbox.extraHomePaths = [
      ".config/sops"
      "knowledge/secrets"
    ];
    "sane-secrets-dump".suggestedPrograms = [
      "gnugrep"
      "oath-toolkit"
      "sops"
    ];
    # sane-secrets-update-keys is a thin wrapper around sops + some utilities.
    # a bit excessive sandboxing the whole thing even when the utils are sandboxed, eh.
    "sane-secrets-update-keys".sandbox.autodetectCliPaths = "existing";
    "sane-secrets-update-keys".suggestedPrograms = [
      "sops"
    ];

    "sane-shutdown".sandbox = {
      method = "bunpen";
      whitelistSystemctl = true;
    };

    "sane-stop-all-servo".sandbox = {
      whitelistSystemctl = true;
    };

    # if `tee` isn't trustworthy we have bigger problems
    "sane-sudo-redirect".sandbox.enable = false;

    "sane-sync-music" = { };
    "sane-sync-from-iphone".sandbox.method = null; # TODO

    "sane-tag-media".suggestedPrograms = [
      "exiftool" # for (slightly) better sandboxing than default exiftool
    ];
    "sane-tag-media".sandbox = {
      method = "bunpen";
      autodetectCliPaths = "existing";
      whitelistPwd = true; # for music renaming
    };

    "sane-vpn".fs = lib.foldl' (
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
    "sane-vpn".sandbox = {
      enable = false; # `sane-vpn do ...` wraps arbitrary commands; can't sandbox
      # method = "bunpen";
      # net = "all";
      # capabilities = [ "net_admin" ];
      # extraHomePaths = [ ".config/sane-vpn" ];
    };
    "sane-vpn".suggestedPrograms = [
      "gnugrep"
      "gnused"
      "iproute2"
      "nmcli"
      "sane-ip-check"
    ];

    "sane-which" = { };

    "sane-wipe".sandbox = {
      method = "bunpen";
      whitelistDbus.user.call."org.freedesktop.secrets" = "*"; # for `secret-tool` (TODO: reduce)
      whitelistSystemctl = true;
      keepPidsAndProc = true; # so that it can `kill` the programs being wiped
      extraHomePaths = [
        # could be more specific, but at a maintenance cost.
        # TODO: needs updating, now that persisted data lives behind symlinks!
        #       both this list AND the script need patching for that.
        ".cache"
        ".config"
        ".local/share"
        ".librewolf"
        ".mozilla"
        ".persist/ephemeral/.cache"
        ".persist/ephemeral/.config"
        ".persist/ephemeral/.local/share"
        ".persist/ephemeral/.librewolf"
        ".persist/ephemeral/.mozilla"
        ".persist/plaintext/.cache"
        ".persist/plaintext/.config"
        ".persist/plaintext/.local/share"
        ".persist/plaintext/.librewolf"
        ".persist/plaintext/.mozilla"
        ".persist/private/.cache"
        ".persist/private/.config"
        ".persist/private/.local/share"
        ".persist/private/.librewolf"
        ".persist/private/.mozilla"
      ];
    };
    "sane-wipe".suggestedPrograms = [ "pkill" ];
  };
}
