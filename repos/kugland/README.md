# nur-packages

**My personal [NUR](https://github.com/nix-community/NUR) repository**

![Build and populate cache][build-badge]
[![Cachix Cache][cachix-badge]][cachix]

# Packages

- [abnt2ext](./pkgs/abnt2ext/): Extended version of the Brazilian ABNT2
  keyboard layout, for XKB and the Linux console, and `abnt2ext-keymap`, the
  same as a complete XKB keymap file. See the [module](./modules/abnt2ext/) of
  the same name. **(Written by me)**
- [adobe-font-folio](./pkgs/adobe-font-folio/): Adobe Font Folio 11, a
  collection of OpenType fonts (unfree; needs your own copy).
- [alpine-recovery](./pkgs/alpine-recovery/): Alpine recovery system in a
  unified kernel image. See the [module](./modules/alpine-recovery/) of the
  same name.
- [apple-fonts](./pkgs/apple-fonts/): Apple's San Francisco and New York font
  families, downloaded from Apple (unfree).
- [aptos-fonts](./pkgs/aptos-fonts/): Microsoft's Aptos font family, the
  default in Microsoft Office (unfree).
- [auditok](./pkgs/auditok/): An audio/acoustic activity detection and audio
  segmentation tool.
- [bip39](./pkgs/bip39/): Generate BIP-0039 mnemonic phrases. **(Written by
  me)**
- [bop](./pkgs/bop/): Friendly modules for Pure Data vanilla, suited to
  embedded, distributed and miscellaneous digital musical applications.
- [cursor](./pkgs/cursor/): AI-first code editor built on VS Code (unfree).
- [ffsubsync](./pkgs/ffsubsync/): Automagically synchronize subtitles with
  video.
- [locale-en-xx](./pkgs/locale-en-xx/): Source of Xyne's `en_XX` locale:
  English with ISO and POSIX formats. See the
  [module](./modules/locale-en-xx/) of the same name.
- [musescore](./pkgs/musescore/): Free and open-source music notation software
  for creating, playing and printing sheet music (packaged from the upstream
  AppImage).
- [my-bookmarks-pl](./pkgs/my-bookmarks-pl/): Simple script to manage
  bookmarks in a text file and display them using rofi. **(Written by me)**
- [neocities-deploy](./pkgs/neocities-deploy/): CLI tool for deploying your
  Neocities site. **(Written by me)**
- [pd-midifile](./pkgs/pd-midifile/): Read and write MIDI files (.mid) with
  Pd.
- [pd-vstplugin](./pkgs/pd-vstplugin/): Pd external to load VST2 and VST3
  plugins.
- [psfnova](./pkgs/psfnova/): Bitmap font for the Linux console, in many
  charsets and two sizes. See the [module](./modules/psfnova/) of the same
  name. **(Written by me)**
- [pysubs2](./pkgs/pysubs2/): A Python library for editing subtitle files.
- [rpl](./pkgs/rpl/): Command-line tool for renaming files using Perl
  expressions. **(Written by me)**

# Modules

The modules are exported through the flake as `modules.nixos.<name>` and
`modules.homeManager.<name>`.

## NixOS modules

Each module's directory has a README with its options and more details.

- [abnt2ext](./modules/abnt2ext/) (`i18n.abnt2ext`): Sets up the ABNT2
  Extended keyboard layout for X11, the login screen and the consoles.
- [adblock](./modules/adblock/) (`networking.adblock`): Blocks ads and other
  unwanted hosts using
  [StevenBlack's hosts](https://github.com/StevenBlack/hosts) lists, in
  `/etc/hosts` and/or `unbound`.
- [alpineRecovery](./modules/alpine-recovery/) (`boot.alpineRecovery`): Keeps
  an Alpine recovery image on the ESP, next to the generations of lanzaboote
  or systemd-boot. It can unlock, mount and enter the host's NixOS.
- [autossh-tunnels](./modules/autossh-tunnels/) (`services.autosshTunnels`):
  Keeps SSH port forwards alive with `autossh`, in sandboxed systemd services.
- [bindMounts](./modules/bind-mounts/) (`systemd.bindMounts`): Declares bind
  mounts as systemd mount units from a simple `{ "/where" = "/what"; }`
  attribute set, optionally idmapped.
- [google-authenticator-singlesecret](./modules/google-authenticator-singlesecret/)
  (`security.google-authenticator-singlesecret`): Two-factor authentication
  for `su`/`sudo` with a single root-protected TOTP secret.
- [issue](./modules/issue/) (`console.issue`): Generates a colorful
  `/etc/issue` that shows the IP addresses of chosen network interfaces.
- [lanzaboote-memtest86](./modules/lanzaboote-memtest86/)
  (`boot.loader.systemd-boot.memtest86`): Makes nixpkgs' option for Memtest86+
  work with lanzaboote, signed with its keys.
- [locale-en-xx](./modules/locale-en-xx/) (`i18n.locale-en-xx`): Adds Xyne's
  `en_XX.UTF-8@POSIX` locale: English with ISO 8601 dates and 24-hour time.
- [psfnova](./modules/psfnova/) (`console.psfnova`): Uses the PSF Nova font on
  the virtual consoles, with the charsets and characters of your choice.
- [upnp](./modules/upnp/) (`networking.upnp`): Forwards TCP/UDP ports on your
  router via UPnP, refreshed on a timer.

## Home Manager modules

- [abnt2ext](./modules/abnt2ext/#home-manager) (`i18n.abnt2ext`): Installs the
  ABNT2 Extended keyboard layout, and uses it in Sway, Hyprland and KDE
  Plasma.

# Overlays

_Sorry, no overlays yet._

# License

All the Nix expressions in this repository are licensed under the
[MIT license](./LICENSE). The packages themselves are licensed under the
licenses specified by their respective authors.

[build-badge]:
  https://github.com/kugland/nur-packages/workflows/Build%20and%20populate%20cache/badge.svg
[cachix-badge]: https://img.shields.io/badge/cachix-kugland-blue.svg
[cachix]: https://kugland.cachix.org
