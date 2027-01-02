{
  config,
  lib,
  pkgs,
  ...
}:

let
  declPackageSet = pkgs: {
    packageUnwrapped = null;
    suggestedPrograms = pkgs;
  };
in
{
  sane.programs = {
    # PACKAGE SETS

    # packages which are unavoidably enabled system-wide by default nixos deployment
    # the only real reason to make a proper package set out of these is for documentation
    # and to allow them to be easily replaced by sandboxed versions.
    # nixosBuiltins = {
    #   enableFor.system = lib.mkDefault true;
    #   packageUnwrapped = null;
    #   suggestedPrograms = [
    #     "nixosBuiltinsNet"
    #   ]
    #   ++ lib.optionals ((config.networking.wireless or { }).enable or false) [ "nixosBuiltinsWireless" ];
    # };
    # nixosBuiltinsNet = declPackageSet [
    #   # from nixos/modules/tasks/network-interfaces.nix
    #   "host"
    #   "iproute2"
    #   "iputils"
    #   "net-tools"
    # ];
    # nixosBuiltinsWireless = declPackageSet [
    #   # from nixos/modules/tasks/network-interfaces.nix
    #   # if config.networking.wireless.enable
    #   # "wirelesstools" # XXX(2026-01-22): provides bin/iw* -- not needed -- doesn't build for pkgsMusl
    #   "iw"
    # ];

    coreShellUtils = declPackageSet [
      # "cat"
      "coreutils"
      "curl"
      "cut"
      "date"
      "diff"
      "dig"
      "file"
      "findutils"
      "free"
      "gnutar"
      "gzip"
      "hostname"
      "htop"
      "iputils" # ping
      "kill"
      "killall"
      "less"
      "lsof"
      "man-db" # critical for `man -k` or `apropos` to work
      "man-pages"
      "man-pages-posix"
      # "nano"
      "ncurses" # clear/reset/tput reset
      "netcat"
      "nix"
      "ps"
      "pstree"
      "readlink"
      # "rm"
      # "s6-rc"  # service manager
      # "screen"
      "sleep"
      "sponge"
      "ssh"
      "sysctl"
      "tree"
      "unlink"
      "uptime"
      # "uuidgen"
      # "watch"
      "wget"
      "xxd"
      "xz"
      # "yes"
      "zsh"
      "zstd"
    ];

    sysadminUtils = declPackageSet [
      "sysadminExtraUtils"
      #
      "ausyscall"
      "bandwhich" # network/bandwidth monitor
      "binwalk"
      # "bridge-utils" # for brctl; debug linux "bridge" inet devices
      "btop"
      "btrfs-progs"
      "cacert.unbundled" # some services require unbundled /etc/ssl/certs
      "captree"
      # "ck"  # semantic code search (`ck --sem "where is X defined"`)
      # "cocoindex-code"
      "cryptsetup"
      "ddrescue"
      "dmesg"
      "dmidecode" # to query low-level hardware details like RAM modules
      "dtc" # device tree [de]compiler
      "e2fsprogs" # resize2fs
      "efibootmgr"
      "ethtool"
      "fatresize"
      # "fwupd"
      "gptfdisk" # gdisk
      "hdparm"
      "erdtree" # like normal `tree` but colorful & prints sizes
      "errno"
      "evtest"
      # "expect"
      "fd"
      "fftest" # for debugging moby haptics/vibrator, mostly
      "forkstat" # monitor every spawned/forked process
      "gawk"
      "gdb" # to debug segfaults
      "git"
      # "hping"
      "htpasswd"
      "ifconfig"
      "iftop"
      # "ipmitool"
      # "inetutils" # for telnet
      "iotop"
      "iproute2"
      # "iptables"
      # "iw"
      "lftp"
      "jq"
      # "libcap_ng" # for `netcap`, `pscap`, `captest`
      "libgpiod" # `gpiodetect`, `gpioinfo`, `gpiomon`, ...
      # "libqmi" # for `qmicli` modem control
      "losetup"
      "lsblk"
      "lscpu"
      # "miniupnpc"
      "mmcli"
      "mount"
      #  "ncdu"  # ncurses disk usage. doesn't cross compile (zig)
      "neovim"
      "nethogs"
      "nfs-utils" # required, for mounting nfs filesystems
      "nix-tree"
      "nmap"
      "nmcli"
      "nmon"
      # "nvimpager"
      "nvme-cli" # nvme
      "nvtop" # supports AMD, intel, etc despite the name
      "openssl"
      "page"
      "parallel"
      "parted"
      "pciutils"
      "picocom" # serial TTY
      "powertop"
      "procs" # a better `ps`
      "pv"
      "ripgrep"
      "rsync"
      "see-cat" # pretty-print equivalent to 'cat'
      # "setsid"
      "smartmontools" # smartctl
      "snitch" # a better lsof
      "socat"
      "sshpass"
      "strace"
      "su"
      "subversion"
      "systemctl"
      "tcpdump"
      "umount"
      "unshare"
      "usbutils" # lsusb
      # "util-linux"
      # "valgrind"
      # "wirelesstools"  # iwlist
      # "xq"  # jq for XML
      # "zfs"  # doesn't cross-compile (requires samba)
    ];
    sysadminExtraUtils = declPackageSet [
      "sqlite" # to debug sqlite3 databases
    ];

    # TODO: split these into smaller groups.
    # - moby doesn't want a lot of these.
    # - categories like
    #   - dev?
    #   - debugging?
    consoleUtils = declPackageSet [
      "alsa-utils" # for aplay, speaker-test
      # "bc" # CLI calculator
      # "cdecl"  # like <https://cdecl.org>. `cdecl explain 'struct foo *const inst'`
      # "cdrtools"
      # "clinfo"
      # "colordiff"
      # "dmidecode"
      "dtrx" # `unar` alternative, "Do The Right eXtraction"
      # "efivar"
      "exiftool"
      "eza" # a better 'ls'
      # "flashrom"
      "fuseftp"
      "git" # needed as a user package, for config.
      # "glib"  # for `gsettings`
      # "gnupg"
      # "gocryptfs"
      # "gopass"
      # "gopass-jsonapi"
      # "helix"  # text editor
      "htop" # needed as a user package, for ~/.config/htop
      "hyperfine" # benchmarking tool
      # "kagi"
      "kagi-cli"
      # "kagi-ken-cli"
      "lddtree"
      # "libsecret"  # for managing user keyrings (secret-tool)
      # "lm_sensors"  # for sensors-detect
      "lpac" # for configuring eSIM profiles
      # "lshw"
      # "memtester"
      "mercurial" # hg
      "mimeo" # like xdg-open
      "mozlz4a" # for extracting .mozlz4 files (firefox)
      "neovim" # needed as a user package, for swap persistence
      "nix" # needed as user package, for ~/.cache/nix persistence
      # "net-tools"
      # "networkmanager"
      # "nvimpager"  # needed as a user package, for config.
      # "nixos-generators"
      # "node2nix"
      # "oathToolkit"  # for oathtool
      "objdump"
      "oils-for-unix"
      "page" # needed as a user package, for config.
      "patchelf"
      "pi-coding-agent"
      # "ponymix"
      "pulsemixer"
      "python3-repl"
      # "python3.pkgs.eyeD3"  # music tagging
      "readline" # for the config
      "ripgrep" # needed as a user package so that its user-level config file can be installed
      # "rsyslog"  # KEEP THIS HERE if you want persistent logging (TODO: port to systemd, store in /var/log/...)
      "sane-bt-add"
      "sane-bt-rm"
      "sane-bt-search"
      "sane-bt-show"
      "sane-date-set"
      "sane-deadlines"
      "sane-find-dotfiles"
      "sane-ip-check"
      "sane-private-do"
      "sane-private-unlock"
      "sane-reboot"
      "sane-reclaim-boot-space"
      "sane-reclaim-disk-space"
      "sane-secrets-dump"
      "sane-secrets-unlock"
      "sane-secrets-update-keys"
      "sane-shutdown"
      "sane-sudo-redirect"
      "sane-sysload"
      "sane-tag-media"
      "sane-vpn"
      "sane-which"
      "sane-wipe"
      "sc-im" # CLI spreadsheet editor
      "snapper"
      "sops" # for manually viewing secrets; outside `sane-secrets` (TODO: improve sane-secrets!)
      "speedtest-cli"
      "ssh" # specified as a user program, to enable ssh-agent service
      "ssh-to-age" # used when provisioning a new nixos host
      "strings"
      # "sudo"
      # "tageditor"  # music tagging
      # "unar"  # for literal .ar files (apparently not supported by dtrx?)
      "unzip"
      "wireguard-tools" # for `wg`
      "xdg-ninja"
      "xdg-open"
      # "yarn"
    ];

    pcConsoleUtils = declPackageSet [
      # "claude-code"
      # "crush"
      "dasht" # docset documentation viewer
      # "gh"  # MS GitHub cli
      # "gh-dash"  # GitHub TUI client
      "haredoc"
      # "mistral-vibe"
      "nix-check-deps" # run `nix-check-deps packageName -f .` before submitting stuff upstream
      "nix-index"
      "nixfmt" # run `nixfmt path/to/package.nix` before submitting stuff upstream
      "nixpkgs-hammering"
      "nixpkgs-review"
      "qmk-udev-rules"
      # "sane-clone"
      # "sane-dev-cargo-loop"
      "sane-profile"
      "sequoia-sq" # gpg tool
      # "via"
      # "wally-cli"
      # "zsa-udev-rules"
    ];

    consoleMediaUtils = declPackageSet [
      # "catt"  # cast videos to chromecast
      # "sblast"  # cast audio to UPNP/DLNA devices (via pulseaudio sink)
      "ffmpeg"
      "go2tv" # cast videos to UPNP/DLNA device (i.e. tv).
      "imagemagick"
      "sane-cast" # cast videos to UPNP/DLNA, with compatibility
      "sox_ng"
      "yt-dlp"
    ];

    pcTuiApps = declPackageSet [
      "aerc" # email client
      # "cassini"  # Elegoo printer control. need here especially, for opening firewalls.
      # "mslicer"
      # "msmtp"  # sendmail
      # "offlineimap"  # email mailbox sync
      # "sfeed"  # RSS fetcher
      # "uvtools"
      # "visidata"  # TUI spreadsheet viewer/editor
      "w3m" # web browser
    ];

    # devPkgs = declPackageSet [
    #   "cargo"
    #   "clang"
    #   "lua"
    #   "nodejs"
    #   "rustc"
    #   # "tree-sitter"
    # ];

    gameApps = declPackageSet [
      "animatch"
      # "gnome-2048"
      # "hitori"  # like sudoku
      # "quadrapassel"  # like tetris
      "space-cadet-pinball" # LMB/RMB controls (bindable though. volume buttons?)
    ];

    pcGameApps = declPackageSet [
      # "andyetitmoves" # TODO: fix build!
      # "armagetronad"  # tron/lightcycles; WAN and LAN multiplayer
      "celeste64"
      # "cutemaze"      # meh: trivial maze game; qt6 and keyboard-only
      # "cuyo"          # trivial puyo-puyo clone
      # "endless-sky"     # space merchantilism/exploration
      # "factorio"
      # "frozen-bubble"   # WAN + LAN + 1P/2P bubble bobble
      # "hase"            # WAN worms game
      # "hedgewars"     # WAN + LAN worms game (5~10 people online at any moment; <https://hedgewars.org>)
      # "libremines"    # meh: trivial minesweeper; qt6
      # "mario0"        # SMB + portal
      # "mindustry"
      # "minesweep-rs"  # CLI minesweeper
      # "nethack"
      # "osu-lazer"
      # "pinball"       # 3d pinball; kb/mouse. old sourceforge project
      # "powermanga"    # STYLISH space invaders derivative (keyboard-only)
      "puyovs" # Puyo Puyo clone
      # "shattered-pixel-dungeon"  # doesn't cross compile
      # "sm64ex-coop"
      "sm64coopdx"
      "steam"
      # "supertux"  # keyboard-only controls
      # "supertuxkart"  # poor FPS on pinephone
      # "tumiki-fighters" # keyboard-only
      "vvvvvv" # keyboard-only controls
      # "wine"
      "zelda64recomp"
    ];

    guiApps = declPackageSet [
      # package sets
      "gameApps"
      "guiBaseApps"
    ];

    guiBaseApps = declPackageSet [
      # "abaddon"  # discord client
      # "alacritty"  # terminal emulator
      # "alpaca" # LLM client
      "blanket" # ambient noise generator
      "calls" # gnome calls (dialer/handler)
      "catgirldownloader"
      # "cinnamon-screenshot" # libcamera-based screenshotter, for debugging; should be compatible with gc2145 camera on Pinephone
      "confy" # conference planning app
      "dbus"
      # "dconf"  # or use `gsettings`, with its keyfile backend
      # "delfin"  # Jellyfin client
      "dialect" # language translation
      "dino" # XMPP client
      "dissent" # Discord client (formerly known as: gtkcord4)
      "ebay-epiphany"
      # "emote"
      # "envelope"  # GTK4 email client (alpha)
      # "evince"  # PDF viewer
      # "flare-signal"  # gtk4 signal client
      "foliate" # e-book reader
      "fractal" # matrix client
      # "g4music"  # local music player
      # "gnome.cheese"
      # "gnome-feeds"  # RSS reader (with claimed mobile support)
      # "gnome.file-roller"
      # "geary"  # adaptive e-mail client; uses webkitgtk 4.1
      "gnome-calculator"
      # "gnome-calendar"
      "gnome-clocks"
      "gnome-contacts"
      # "gnome-podcasts"
      # "gnome.gnome-system-monitor"
      # "gnome.gnome-terminal"  # works on phosh
      # "gnome-frog"  # OCR/QR decoder. XXX(2026-10-22): build break due to dependency on broken `posthog`.
      "gnome-maps"
      "gnome-sound-recorder" # a simple microphone recorder/tester
      "gnome-weather"
      "gpodder"
      "gsettings"
      "gst-device-monitor" # for debugging audio/video
      # "gst-launch" # for debugging audio/video
      # "gthumb"
      "kagi-epiphany"
      # "lemoa"  # lemmy app
      # "libcamera" # for `cam` binary (useful for debugging cameras)
      "libnotify" # for notify-send; debugging
      # "lollypop"
      "loupe" # image viewer
      "lpa-gtk" # eSIM profile manager (experimental)
      "engrampa" # archive manager
      "mepo" # maps viewer
      # "mesa-demos"  # for eglinfo, glxinfo & other testing tools
      "mpv"
      "networkmanagerapplet"
      # "ntfy-sh"  # notification service
      # "newelle"  # LLM client
      "newsflash" # RSS viewer
      "papers" # PDF viewer
      "pavucontrol"
      "powersupply" # battery viewer
      # "pwsp"  # PipeWire SoundPad -- used to inject noises into the mic
      "pwvucontrol" # pipewire version of pavu
      # "picard"  # music tagging
      "resources" # system monitor
      "sane-color-picker"
      # "seahorse"  # keyring/secret manager
      "signal-desktop"
      # "snapshot" # camera app
      # "spot"  # Gnome Spotify client
      "stamp" # gtk4-native email client
      # "sublime-music"
      # "tdesktop"  # broken on phosh
      # "tokodon"
      "tuba" # mastodon/pleroma client (stores pw in keyring)
      # "v4l-utils"  # for `media-ctl`; to debug cameras: <https://wiki.postmarketos.org/wiki/PINE64_PinePhone_(pine64-pinephone)#Cameras>
      "video-trimmer"
      "vulkan-tools" # vulkaninfo
      # "waifu-downloader"
      # "wezterm"  # terminal emulator
      # "whalebird"  # pleroma client (Electron). input is broken on phosh.
      "wiremix" # wireplumber TUI
      "xdg-terminal-exec"
      # "youtube-tui"
      # "zathura"  # PDF/CBZ/ePUB viewer
    ];

    handheldGuiApps = declPackageSet [
      # "celluloid"  # mpv frontend
      # "chatty"  # matrix/xmpp/irc client  (2023/12/29: disabled because broken cross build)
      # "cozy"  # audiobook player
      "epiphany" # gnome's web browser
      # "iotas"  # note taking app
      "komikku"
      # "koreader"
      "lgtrombetta-compass"
      # "millipixels"  # camera app (libcamera, but does not support PPP as of 2024-11-29)
      "megapixels" # camera app (does not support PPP as of 2024-11-29)
      "megapixels-next" # camera app (which supports PPP, as of 2024-11-29)
      "notejot" # note taking, e.g. shopping list
      # "planify"  # todo-tracker/planner  (XXX(2025-05-16): does not build; gxml tests fail against glib 2.84.1; planify itself fails still, if gxml.doCheck forced false)
      "portfolio-filemanager"
      # "tangram"  # web browser
      "wike" # Wikipedia Reader
      "xarchiver" # archiver, backup option for when engrampa UI overflows screen and is unusale (xarchiver UI fails in different ways)
    ];

    pcGuiApps = declPackageSet [
      # package sets
      "pcGameApps"
      "pcTuiApps"
      ####
      "audacity"
      # "brave"  # for the integrated wallet -- as a backup
      # "cantata"  # music player (mpd frontend)
      # "chromium"  # chromium takes hours to build. brave is chromium-based, distributed in binary form, so prefer it.
      "coppwr" # pipewire graph viewer
      # "cups"
      "discord" # x86-only
      "DTMFtool" # qt5, probably doesn't cross-compile
      # "electrum"
      "element-desktop"
      "firefox"
      "font-manager"
      # "gajim"  # XMPP client. cross build tries to import host gobject-introspection types (2023/09/01)
      "gimp" # broken on phosh
      "google-chrome" # for maximum compatibility
      # "gnome.dconf-editor"
      # "gnome.file-roller"
      # "gnome-disk-utility"
      "gparted"
      "nautilus" # file browser
      # "gnome.totem"  # video player, supposedly supports UPnP
      # "handbrake" # XXX(2026-01-23): broken build
      "inkscape"
      # "jellyfin-media-player"
      # "kdenlive"  # N.B. depends on qtwebengine
      # "keymapp"
      # "kid3"  # audio tagging
      "krita"
      # "libreoffice"  # TODO: replace with an office suite that uses saner packaging?
      # "losslesscut"  # frequently uses a EOL electron
      # "makemkv"  # x86-only
      # "monero-gui"  # x86-only
      "mumble"
      # "nheko"  # Matrix chat client
      "nicotine-plus" # soulseek client
      # "obsidian"
      "openscad" # 3d modeling
      # "rhythmbox"  # local music player
      # "slic3r"
      # "soundconverter"
      # "spotify"  # x86-only
      "tor-browser" # x86-only
      # "vlc"
      "wireshark" # could maybe ship the cli as sysadmin pkg
      # "xterm"  # requires Xwayland
      # "zecwallet-lite"  # x86-only
      # "zulip"
    ];

    # backblaze-b2 = { };

    # INDIVIDUAL PACKAGE DEFINITIONS
    "cacert.unbundled".sandbox.enable = false; # data only

    ccls.sandbox.method = null; # TODO: sandbox

    cinnamon-screenshot.sandbox.method = null;

    coreutils.sandbox.method = null; # TODO: sandbox?? or, reduce in scope
    coreutils.packageUnwrapped = pkgs.coreutils-full;

    ctags-lsp.sandbox.method = null; # TODO: sandbox

    # duplicity = { };

    findutils.sandbox.enable = false; # `find -exec CMD`; `... | xargs CMD`: needs to exec arbitrary commands
    # findutils.sandbox.autodetectCliPaths = "existing";
    # findutils.sandbox.whitelistPwd = true;
    # findutils.sandbox.extraHomePaths = [
    #   # let it follow symlinks to non-sensitive data
    #   ".persist/ephemeral"
    #   ".persist/plaintext"
    # ];

    git-lfs.sandbox.method = null; # TODO: sandbox

    # gitea = { };

    google-chrome.sandbox.enable = false; # google-chrome is my "pleeeaaase work" fallback, so let it do anything.

    # gpsd = { };

    hyperfine.sandbox.enable = false; # it's a launcher

    # provides `ip`, `routel`, `bridge`, others.
    # landlock works fine for most of these, but `ip netns exec` wants to attach to an existing namespace (which requires sudo)
    # and that means we can't use ANY sandboxer for it.
    iproute2.sandbox.method = null; # TODO: sandbox
    # iproute2.sandbox.net = "all";
    # iproute2.sandbox.capabilities = [ "net_admin" ];
    # iproute2.sandbox.extraPaths = [
    #   "/run/netns"  # for `ip netns ...` to work, but maybe not needed anymore?
    #   "/sys/class/net"  # for `ip netns ...` to work
    #   "/var/run/netns"
    # ];

    iptables.sandbox.method = null; # TODO: sandbox
    # iptables.sandbox.net = "all";
    # iptables.sandbox.capabilities = [ "net_admin" ];

    landlock-sandboxer.sandbox.enable = false; # sandbox helper

    libcap_ng.sandbox.enable = false; # TODO: `pscap` can sandbox with bwrap, `captest` and `netcap` with landlock

    libqmi.sandbox.method = null; # TODO: sandbox

    # use: `lsof`; `sudo lsof -i 4`
    lsof.sandbox.keepPidsAndProc = true;
    lsof.sandbox.capabilities = [
      "dac_override"
      "sys_ptrace"
    ];
    # `lsof -i 4` demands we keep net, and also for some reason `/`.
    #   not just everything reachable from `/` (i.e. `/bin`, `/boot`, ...), but `/` itself.
    #   this is the case both for bunpen and for landlock.
    lsof.sandbox.tryKeepUsers = true;
    lsof.sandbox.net = "all";
    lsof.sandbox.extraPaths = [ "/" ];

    # lua = { };

    man-pages.sandbox.enable = false; # data only
    man-pages-posix.sandbox.enable = false; # data only

    meson = { };

    # millipixels.packageUnwrapped = pkgs.millipixels.override {
    #   v4l-utils = config.sane.programs.v4l-utils.packageUnwrapped;  # necessary for cross compilation
    # };
    millipixels.sandbox.method = null; # TODO: sandbox

    mount.sandbox.method = null; # TODO: sandbox

    # mslicer.sandbox.method = null;  # TODO: sandbox

    nfs-utils.sandbox.method = null; # TODO: sandbox

    nix-zsh-completions.sandbox.method = null;

    # nodejs = { };

    # settings (electron app)
    obsidian.persist.byStore.plaintext = [ ".config/obsidian" ];

    oils-for-unix.sandbox.enable = false; # it's a shell; doesn't make sense to sandbox

    passt.sandbox.enable = false; # sandbox helper (netns specifically)

    pulseaudio.sandbox.method = null; # TODO: sandbox

    qemu.sandbox.enable = false; # it's a launcher
    qemu.buildCost = 2;

    qemu-aarch64.sandbox.enable = false; # it's a launcher
    qemu-aarch64.buildCost = 1;

    rustc.sandbox.method = null; # TODO: sandbox

    # rustup = { };

    sane-die-with-parent.sandbox.enable = false; # it's a launcher; can't sandbox

    sane-dtmf.sandbox.enable = false; # data-only package

    screen.sandbox.enable = false; # tty; needs to run anything

    setsid.sandbox.enable = false; # it's a launcher: can't sandbox

    # snapshot camera, based on libcamera
    # TODO: enable dma heaps for more efficient buffer sharing: <https://gitlab.com/postmarketOS/pmaports/-/issues/2789>
    snapshot.sandbox.method = null; # TODO: sandbox

    sourcekit-lsp.sandbox.method = null; # TODO: sandbox

    strace.sandbox.enable = false; # needs to `exec` its args, and therefore support *anything*

    su.sandbox.enable = false;
    sudo.sandbox.enable = false;

    umount.sandbox.method = null; # TODO: sandbox
    util-linux.sandbox.method = null; # TODO: possible to sandbox if i specify a different profile for each of its ~50 binaries

    uvtools.sandbox.method = null; # TODO: sandbox

    valgrind.buildCost = 1;
    valgrind.sandbox.enable = false; # it's a launcher: can't sandbox

    watch.sandbox.enable = false; # it executes the command it's given

    xdg-email.sandbox.method = null; # TODO: sandbox
    xdg-settings.sandbox.method = null; # TODO: sandbox

    xterm.sandbox.enable = false; # need to be able to do everything

    yarn.persist.byStore.plaintext = [ ".cache/yarn" ];
  };

  sane.persist.sys.byStore.plaintext = lib.mkIf config.sane.programs.guiApps.enabled [
    # "/var/lib/alsa"                # preserve output levels, default devices
    {
      # backlight brightness; MUST be `bind`, else systemd loses its shit with "Too many levels of symbolic links".
      path = "/var/lib/systemd/backlight";
      method = "bind";
    }
  ];

  # hardware.graphics = lib.mkIf config.sane.programs.guiApps.enabled ({
  #   # this links /run/opengl-drivers -> ${mesa}, and is actually critical for certain applications.
  #   # for example, sway refuses to launch w/o /run/opengl-drivers linked.
  #   enable = true;
  # } // (lib.optionalAttrs pkgs.stdenv.isx86_64 {
  #   # for 32 bit applications
  #   # upstream nixpkgs forbids setting enable32Bit unless specifically x86_64 (so aarch64 isn't allowed)
  #   # enable32Bit = lib.mkDefault true;
  # }));

  system.activationScripts.notifyActive = lib.mkIf config.sane.programs.guiApps.enabled {
    text =
      let
        notify-active =
          user:
          let
            env = config.sane.users.colin.environment."${user}" or { };
          in
          pkgs.writeShellScriptBin "notify-active-inner" ''
            export PATH="$PATH:${lib.getBin pkgs.libnotify}/bin"
            ${lib.optionalString (env ? DBUS_SESSION_BUS_ADDRESS) ''
              export DBUS_SESSION_BUS_ADDRESS=''${DBUS_SESSION_BUS_ADDRESS:-${env.DBUS_SESSION_BUS_ADDRESS}}
            ''}

            systemConfig="$1"
            NIXOS_VERSION="$(cat $systemConfig/nixos-version)"

            if [ -n "$DBUS_SESSION_BUS_ADDRESS" ]; then
              notify-send "nixos activated" "version: $NIXOS_VERSION"
            fi
          '';
      in
      lib.concatStringsSep "\n" (
        lib.mapAttrsToList (
          user: en:
          lib.optionalString en ''${lib.getExe pkgs.sudo} -u "${user}" "${lib.getExe (notify-active user)}" "$systemConfig" > /dev/null''
        ) config.sane.programs.guiApps.enableFor.user
      );
  };
}
