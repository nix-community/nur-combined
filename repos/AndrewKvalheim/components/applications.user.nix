{ config, lib, pkgs, ... }:

let
  inherit (builtins) elem filter listToAttrs;
  inherit (config) home system;
  inherit (config.programs) kitty;
  inherit (lib) concatMapAttrs escapeShellArg foldlAttrs genAttrs' getExe getExe' imap0 mkOption nameValuePair replaceString splitString throwIfNot;
  inherit (lib.generators) toINI toKeyValue toYAML;
  inherit (lib.hm.gvariant) mkTuple mkUint32;
  inherit (pkgs) formats makeAutostartItem onlyBinMan;
  inherit (pkgs.writers) writeTOML;
  inherit (import ../library/utilities.lib.nix { inherit lib; }) requireBig;

  palette = import ../library/palette.lib.nix { inherit lib pkgs; };

  defaultApplicationPackages = [
    "bobby"
    "decibels"
    "fstl"
    "gnome-font-viewer"
    "loupe"
    "papers"
    "showtime"
  ];
in
{
  imports = [
    ../library/nautilus-scripts.user.nix
    ../library/organize-downloads.user.nix
  ];

  options = {
    programs.gopass.settings = mkOption { type = (formats.ini { }).type; default = { }; };
  };

  config = {
    # Unfree packages
    nixpkgs.config.allowUnfreePackages = [
      "ffmpeg"
    ];

    assertions = let pnames = map (p: p.pname or null) home.packages; in map
      (pname: { assertion = elem pname pnames; message = "Default application not in home.packages: ${pname}"; })
      defaultApplicationPackages;

    # Associations
    xdg.mimeApps = {
      enable = true;
      defaultApplicationPackages = filter (p: p ? pname && elem p.pname defaultApplicationPackages) home.packages;
      defaultApplications = foldlAttrs (byType: handler: types: byType // (listToAttrs (map (type: nameValuePair type handler) types))) { } {
        "codium.desktop" = [ "application/gpx+xml" "application/json" "application/rss+xml" "application/x-shellscript" "application/xml" "message/rfc822" "text/markdown" "text/plain" ];
        "firefox.desktop" = [ "application/xhtml+xml" "text/html" "x-scheme-handler/http" "x-scheme-handler/https" ];
        "org.gnome.Loupe.desktop" = [ "image/heif" ];
        "org.gnome.Maps.desktop" = [ "x-scheme-handler/geo" ];
        "org.gnome.Nautilus.desktop" = [ "inode/directory" "x-scheme-handler/file" ];
        "writer.desktop" = [ "application/vnd.oasis.opendocument.text" "application/vnd.openxmlformats-officedocument.wordprocessingml.document" ];
      };
    };
    xdg.configFile."mimeapps.list".force = true; # Workaround for nix-community/home-manager#1213

    # Modules
    programs.fastfetch.enable = true;
    programs.fd.enable = true;
    programs.gopass.settings = {
      core.autosync = false;
      edit.auto-create = true;
    };
    programs.joplin-desktop = {
      enable = true;
      settings = {
        "locale" = "en_US";
        "dateFormat" = "YYYY-MM-DD";
        "timeFormat" = "HH:mm";
        "export.pdfPageSize" = "Letter";
        "showTrayIcon" = true;
        "startMinimized" = true;
        "style.editor.fontFamily" = "Iosevka Custom Proportional";
        "style.editor.monospaceFontFamily" = "Iosevka Custom Mono";
        "editor.spellcheckBeta" = true; # laurent22/joplin#6453
      };
    };
    programs.jq.enable = true;
    programs.numbat = {
      enable = true;
      settings = {
        exchange-rates.fetching-policy = "on-first-use";
        intro-banner = "off";
        prompt = "❯ ";
      };
    };
    programs.ripgrep.enable = true;
    programs.ssh = {
      enable = true;
      enableDefaultConfig = false; # Deprecated
      includes = [ "config.d/*" ];
      extraOptionOverrides.PreferredAuthentications = "publickey";
    };
    programs.visidata = {
      enable = true;
      visidatarc = with pkgs; toKeyValue { } {
        "options.clipboard_copy_cmd" = getExe' wl-clipboard "wl-copy";
        "options.clipboard_paste_cmd" = "${getExe' wl-clipboard "wl-paste"} --no-newline";
      };
    };

    # Packages
    home.packages = with pkgs; [
      # 3D model
      fstl

      # Audio
      decibels

      # Container/VM
      dive

      # Command line
      just
      just-local
      moor
      moreutils
      trash-cli
      udo

      # Data
      bobby
      ijq
      jless
      miller
      sort-domains
      sqlitebrowser
      uniscribe
      xan
      yq

      # Disk
      hdparm
      popsicle
      smartmontools

      # Document
      img2pdf
      kdePackages.okular
      gnome-text-editor
      papers
      pdfarranger
      pdfcpu
      poppler-utils
      pup
      simple-scan

      # Desktop
      (makeAutostartItem { name = "com.tomjwatson.Emote"; package = emote; })
      gnome-decoder
      (onlyBinMan libnotify)
      pwvucontrol
      wl-clipboard

      # File
      binsider
      concessio
      duperemove
      file
      file-roller
      fq
      magic-wormhole
      nautilus
      rsync
      unln
      unzip
      warp

      # Font
      gnome-font-viewer
      gucharmap
      texlive.pkgs.albatross

      # Geospatial
      gnome-maps

      # Image
      cavif
      darktable
      efficient-compression-tool
      exiftool
      gifsicle
      gimp3-with-plugins
      gradia
      guetzli
      identity
      imagemagickBig
      (inkscape-with-extensions.override { inkscapeExtensions = with inkscape-extensions; [ applytransforms ]; })
      (onlyBinMan libheif)
      (onlyBinMan libjxl)
      (onlyBinMan libwebp)
      loupe
      mozjpeg-simple
      oxvg
      pngquant
      pngtools
      svgo

      # Network
      dig
      doh
      hurl
      ipcalc
      iperf
      mtr
      netdiscover
      oha
      spf-check
      spf-tree
      step-cli
      whois
      wireguard-tools
      xh

      # Nix
      add-words
      audit-nix-roots
      bubblewrap # Dependency of nixpkgs-review --sandbox
      hydra-check
      nix-fast-build
      nix-output-monitor
      nix-preview
      nix-top
      nix-tree
      nixpkgs-hammering
      nixpkgs-review
      nom-wrappers

      # Secret
      gopass
      gopass-env
      gopass-ydotool
      (onlyBinMan libsecret)
      pwgen
      xkcdpass

      # Software
      bacon
      cargo-msrv
      patchutils

      # System
      bustle
      d-spy
      dconf-editor
      displaycal
      dua
      gnome-console
      gnome-system-monitor
      htop
      isd
      killall
      lsof
      multitail
      off
      s-tui
      snitch
      usbutils
      watchlog
      wev
      xev

      # Video
      constrict
      (requireBig (ffmpeg.override { withUnfree = true; withFdkAac = true; }))
      guvcview
      showtime
      v4l-utils
      vivictpp
    ];

    # Nautilus scripts
    nautilusScripts = with pkgs; let
      by-type = {
        "HEIF/JPEG" = {
          "✏️ Strip geolocation".xargs = "nice ${getExe exiftool} -overwrite_original -gps:all= -xmp:geotag=";
        };
        "HEIF/PNG" = {
          "➡️ AVIF/JPEG…".each = ''${getExe image-quality-gradient} "$path"'';
        };
        "JPEG" = {
          "➡️ JPEG XL".each = ''
            nice ${getExe' libjxl "cjxl"} --effort '10' --lossless_jpeg '1' "$path" "''${path%.jpg}.jxl"
            touch --reference "$path" "''${path%.jpg}.jxl"
          '';
        };
        "PNG" = {
          "➡️ Quantized PNG…".each = ''
            ${getExe pngquant-interactive} --suffix '.qnt' "$path"
            nice ${getExe efficient-compression-tool} -8 -keep -quiet "''${path%.png}.qnt.png"
          '';
          "➡️ WebP".each = ''
            nice ${getExe' libwebp "cwebp"} -quiet -lossless -q '100' "$path" -o "''${path%.png}.webp"
            touch --reference "$path" "''${path%.png}.webp"
          '';
          "✏️ Optimize".xargs = ''
            nice ${getExe efficient-compression-tool} -8 -keep -quiet --mt-file \
            2> >(${getExe zenity} --width 600 --progress --pulsate --auto-close --auto-kill)
          '';
          "✏️ Trim".xargs = "-n 1 -P ${escapeShellArg system.host.metrics.cpuCores} nice ${getExe' imagemagick "mogrify"} -trim";
        };
      };
    in
    concatMapAttrs
      (types: concatMapAttrs
        (name: script: genAttrs' (splitString "/" types)
          (type: nameValuePair "${type}…/${replaceString "/" "⧸" name}" script)))
      by-type;

    # Clipboard handlers
    programs.process-clipboard.handlers = [
      # Issue reference → open GitHub URL (TODO: Handle other forges)
      {
        condition = ''[[ "$text" =~ ^([^/#]*)/([^/#]*)#([[:digit:]]*)$ ]]'';
        action = ''xdg-open "https://github.com/''${BASH_REMATCH[1]}/''${BASH_REMATCH[2]}/issues/''${BASH_REMATCH[3]}"'';
      }
      # Issue URL → copy markdown link
      {
        condition = ''[[ "$text" =~ ^(https://[^/]+/([^/]+/[^/]+)/(issues|pull|pulls)/([[:digit:]]+))$ ]]'';
        action = ''replace_with "[''${BASH_REMATCH[2]}#''${BASH_REMATCH[4]}](''${BASH_REMATCH[1]})"'';
      }
    ];

    # Configuration
    home.sessionVariables = {
      ADD_WORDS_WORDLIST_PATH = ./assets/words.txt;
      ANSIBLE_NOCOWS = "🐄"; # Workaround for ansible/ansible#10530
      MOOR = "--tab-size 4 --wrap";
      PAGER = "${getExe pkgs.moor} --quit-if-one-screen";
      PYTHON_KEYRING_BACKEND = "keyring.backends.fail.Keyring"; # Workaround for python-poetry/poetry#8761
      SYSTEMD_PAGER = "${getExe pkgs.moor} --quit-if-one-screen";
      SYSTEMD_PAGERSECURE = "true"; # moor supports `LESSSECURE`
      UV_PYTHON_DOWNLOADS = "never";
    };
    xdg.configFile."cargo-release/release.toml".source = writeTOML "release.toml" {
      push = false;
      publish = false;
      pre-release-commit-message = "Version {{version}}";
      tag-message = "Version {{version}}";
    };
    xdg.configFile."isd_tui/config.yaml".text = toYAML { } {
      main_keybindings = {
        toggle_mode = throwIfNot (kitty.keybindings ? "ctrl+t") "No conflict" "ctrl+m";
      };
    };
    home.file.".npmrc".text = toKeyValue { } {
      fund = false;
      ignore-scripts = true;
      sign-git-tag = true;
      update-notifier = false;
    };
    xdg.configFile."rustfmt/rustfmt.toml".source = writeTOML "rustfmt.toml" {
      condense_wildcard_suffixes = true;
      # error_on_unformatted = true; # Pending rust-lang/rustfmt#3392
      use_field_init_shorthand = true;
      use_try_shorthand = true;
    };
    home.file.".shellcheckrc".text = "disable=SC1111";
    home.file.".ssh/config.d/.keep".text = "";
    dconf.settings."org/gnome/gnome-system-monitor" = with palette.hex; {
      cpu-colors = imap0 (i: c: mkTuple [ (mkUint32 i) c ]) (
        {
          "4" = [ red orange green blue ];
          "6" = [ red orange yellow green blue purple ];
          "8" = [ red vermilion orange yellow green teal blue purple ];
          "12" = [ red red-dim orange orange-dim yellow yellow-dim green green-dim blue blue-dim purple purple-dim ];
          "16" = [ red red-dim vermilion vermilion-dim orange orange-dim yellow yellow-dim green green-dim teal teal-dim blue blue-dim purple purple-dim ];
        }."${toString system.host.metrics.cpuCores}"
      );
      mem-color = orange;
      swap-color = purple;
      net-in-color = blue;
      net-out-color = red;
    };
    xdg.configFile."gopass/config".text = toINI { } config.programs.gopass.settings;
    xdg.configFile."watchlog/config.scfg".text = ''
      delay: 1m
      permanent-delay: never
    '';
  };
}
