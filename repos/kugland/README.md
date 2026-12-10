# nur-packages

**My personal [NUR](https://github.com/nix-community/NUR) repository**

![Build and populate cache](https://github.com/kugland/nur-packages/workflows/Build%20and%20populate%20cache/badge.svg)
[![Cachix Cache](https://img.shields.io/badge/cachix-kugland-blue.svg)](https://kugland.cachix.org)

# Packages

- [auditok](./pkgs/auditok/): An audio/acoustic activity detection and audio segmentation tool.
- [bip39](./pkgs/bip39/): Generate BIP-0039 mnemonic phrases. **(Written by me)**
- [bop](./pkgs/bop/): Friendly modules for Pure Data vanilla, suited to embedded, distributed and
  miscellaneous digital musical applications.
- [cursor](./pkgs/cursor/): AI-first code editor built on VS Code (unfree).
- [ffsubsync](./pkgs/ffsubsync/): Automagically synchronize subtitles with video.
- [musescore](./pkgs/musescore/): Free and open-source music notation software for creating,
  playing and printing sheet music (packaged from the upstream AppImage).
- [my-bookmarks-pl](./pkgs/my-bookmarks-pl/): Simple script to manage bookmarks in a text file and
  display them using rofi. **(Written by me)**
- [neocities-deploy](https://github.com/kugland/neocities-deploy): CLI tool for deploying your
  Neocities site. **(Written by me)** Built from the upstream repo's own package definition, at
  the revision pinned in `flake.lock`.
- [pd-midifile](./pkgs/pd-midifile/): Read and write MIDI files (.mid) with Pd.
- [pd-vstplugin](./pkgs/pd-vstplugin/): Pd external to load VST2 and VST3 plugins.
- [pysubs2](./pkgs/pysubs2/): A Python library for editing subtitle files.
- [rpl](https://github.com/kugland/rpl): Command-line tool for renaming files using Perl
  expressions. **(Written by me)** Built from the upstream repo's own package definition, at
  the revision pinned in `flake.lock`.

# Modules

The modules are exported through the flake as `modules.nixos.<name>` and
`modules.homeManager.<name>`.

## NixOS modules

- [adblock](./modules/adblock.nix) (`networking.adblock`): Blocks hosts using
  [StevenBlack's hosts](https://github.com/StevenBlack/hosts) lists. Choose any mix of the `ads`,
  `fakenews`, `gambling`, `porn` and `social` recipes, allow-list hosts you need, and write the
  entries to `/etc/hosts` and/or the `unbound` config.
- [autossh-tunnels](./modules/autossh-tunnels.nix) (`services.autosshTunnels`): Keeps persistent
  SSH sessions alive with `autossh` (on top of `services.autossh`), each one carrying a set of
  local (`-L`) or reverse (`-R`) port forwards, run as a dedicated user in sandboxed systemd
  services.
- [bindMounts](./modules/bind-mounts.nix) (`systemd.bindMounts`): Declares bind mounts as systemd
  mount units from a simple `{ "/where" = "/what"; }` attribute set.
- [google-authenticator-singlesecret](./modules/google-authenticator-singlesecret/): Two-factor
  authentication for `su`/`sudo` with a single root-protected TOTP secret (see below).
- [issue](./modules/issue.nix) (`console.issue`): Generates a colorful `/etc/issue` that shows the
  IP addresses of chosen network interfaces. It reads defaults from `config.hostConfig` and
  `config.scheme`, which are defined in my own configuration, so set `netIfaces` and `colors`
  explicitly if you use it.
- [upnp](./modules/upnp.nix) (`networking.upnp`): Forwards TCP/UDP ports on your router via UPnP
  (`miniupnpc`), with a per-interface systemd service refreshed on a timer, plus nftables rules
  that let SSDP discovery replies through the firewall.

## Home Manager modules

- [firefox-handlers](./modules/firefox-handlers.nix) (`programs.firefox.handlers`): Writes
  Firefox's `handlers.json` declaratively, mapping MIME types and URL schemes to actions and
  helper applications.

## google-authenticator-singlesecret

**I’m not a security expert, so use this at your own risk.**

[**google-authenticator-singlesecret**](./modules/google-authenticator-singlesecret/) is a
module that overlays a patched version of `google-authenticator-libpam` that hardcodes the options
`secret`, `user` and `echo_verification_code` as a workaround to the NixOS module `security.pam`
inability to pass arbitrary options to the Google Authenticator PAM module.

With the original configuration, you can only use secrets stored at your own home directory and
readable by your own user, making it useless for `sudo` (the secret is readable by your user
*before* you acquire privileges). In this version, the secret is readable only by a single user
(default: `totp-auth`), and resides at this user’s home directory (default: `/var/lib/totp-auth`).

This setup only makes sense on a single-user system.

To use this module, add the following to your `configuration.nix`:

```nix
{
  imports = [ pkgs.nur.repos.kugland.modules.google-authenticator-singlesecret ];
  security.pam.services.google-authenticator = {
    enable = true;
    #user = "totp-auth"; # Change the user name if you want
    #secret-dir = "/var/lib/totp-auth"; # Change the secret directory if you want
    echo = true; # If you want the verification code to be echoed to the terminal, I like it.
  };
  security = {
    sudo = {
      enable = true;
      # For some reason, with this config sudo lectures us every time, let's suppress it.
      extraConfig = ''Defaults lecture="never"'';
    };
    pam.services = {
      # Now enable Google Authenticator for su and sudo :-)
      su.googleAuthenticator.enable = true; # enable 2FA for su
      sudo.googleAuthenticator.enable = true; # enable 2FA for sudo
    };
  };
}
```

After adding this and rebuilding your system, you **MUST** run `setup-google-authenticator-singlesecret.sh`
as root to configure the secret for the user you specified. If you don’t, you will not be able
to easily `sudo` again.

# Overlays

*Sorry, no overlays yet.*

# License

All the Nix expressions in this repository are licensed under the [MIT license](./LICENSE).
The packages themselves are licensed under the licenses specified by their respective authors.
