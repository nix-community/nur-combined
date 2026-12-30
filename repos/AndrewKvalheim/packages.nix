resolved: stable:

with import ./library/override-utils.lib.nix { inherit stable; nur = ./nur.nix; search = [ "unstable" "unstable-small" ]; };

let
  inherit (builtins) head match;
  inherit (lib) escapeShellArg makeBinPath versionAtLeast;
  inherit (stable) fetchpatch2 lib;

  community-vscode-extensions = (import <community-vscode-extensions>).extensions.${stable.stdenv.hostPlatform.system}.forVSCodeVersion resolved.vscodium.vscodeVersion;
  open-vsx = { _name = "open-vsx"; vscode-extensions = community-vscode-extensions.open-vsx; };
  vscode-marketplace = { _name = "vscode-marketplace"; vscode-extensions = community-vscode-extensions.vscode-marketplace; };
in
specify {
  "3mf-thumbnailer" = any;
  add-words = any;
  affine-font = any;
  age-gopass = any;
  ai-robots-txt = any;
  album-art = any;
  ansible.version = "≥2.22"; # Compatibility with Python 3.15
  ansible-vault-pass-client = any;
  apex = any;
  attachments.deps = { inherit (import (fetchTarball "https://github.com/NixOS/nixpkgs/archive/303bd8071377433a2d8f76e684ec773d70c5b642.tar.gz") { config.allowUnfree = true; overlays = [ ]; }) yarn2nix-moretea; }; # TODO: Migrate
  audit-nix-roots = any;
  blocky-ui = any;
  bootvine = { patch = ./library/assets/bootvine_contact-info.patch; big = true; }; # Pending wvhulle/bootvine#40
  buildJosmPlugin = any;
  busyserve = any;
  caddy-with-cache-geoip-route53 = any;
  cc-icons-unicode = any;
  ch57x-keyboard-tool = any;
  # chromium.version = "≥160"; # https://crbug.com/40272818 # ETA 2027-01-05
  chunker.dontInstantiate = true /* FIXME: infinite recursion */;
  co2monitor = any;
  dawarich.patch = [ ./library/assets/dawarich_issue-2951.patch ./library/assets/dawarich_viridis.patch ];
  decompiler-mc = any;
  direnv.overlay = d: {
    # Workaround for direnv/direnv#348
    postPatch = let name = ".❯"; in d.postPatch or "" + ''
      grep --files-with-matches --fixed-strings --recursive '.envrc' . \
      | while read -r f; do substituteInPlace "$f" --replace-fail '.envrc' ${escapeShellArg name}; done
      find . -name '.envrc' -execdir mv '.envrc' ${escapeShellArg name} ';'
    '';
    nativeBuildInputs = d.nativeBuildInputs or [ ] ++ [ resolved.go-md2man ];
  };
  dmarc-report-notifier = any;
  doh = any;
  easy-timeline = any;
  email-hash = any;
  emote.overlay = e: { postInstall = e.postInstall or "" + "\nsubstituteInPlace $out/share/applications/com.tomjwatson.Emote.desktop --replace-fail 'Exec=emote' \"Exec=$out/bin/emote\""; }; # Allow desktop entry as entrypoint
  espressif-serial = any;
  fastnbt-tools = any;
  fediblockhole = any;
  feedbin-tools = any;
  filter-imf = any;
  firefox.overlay = w: { makeWrapperArgs = w.makeWrapperArgs ++ [ "--unset" "LC_TIME" ]; }; # Workaround for bugzilla#1269895
  git-diff-image = any;
  git-diff-minecraft = any;
  git-remote = any;
  gopass-await = any;
  gopass-env = any;
  gopass-ydotool = any;
  gpx-reduce = any;
  htop = { patch = ./library/assets/htop_colors.patch; big = true; }; # htop-dev/htop#1416
  image-quality-gradient = any;
  incremental-compress = any;
  inkscape = { patch = ./library/assets/inkscape_png-no-comment.patch; big = true; ccache = true; dontInstantiate = true /* FIXME: infinite recursion */; }; # inkscape/inkscape!7193
  iosevka-custom = any;
  iptables_exporter = any;
  jitsi-meet-electron = { version = "≥2026.8.0"; search = pr 561096 "sha256-uFsFVord8XSOhS+5kbXJjCS5Gmb2GlwAcSa5RgaDyTY="; }; # Pending NixOS/nixpkgs#561096
  jj-dynamic-default-description = any;
  joplin-desktop = { broken = j: versionAtLeast (head (match ".*electronVersion=([[:digit:].]+).*" j.buildPhase)) "44"; search = pr 598659 "sha256-mVGaXZxPN90Ujo/LqGKBNPYRtfPZ97LjATBDiMwccUw="; }; # NixOS/nixpkgs#597420
  josm-hidpi = any;
  josm-imagery-used = any;
  josm-plugin-build-env = any;
  josm-select-sequential = any;
  journal-brief = any;
  just-local = any;
  libgtop = { patch = ./library/assets/libgtop_ignores.patch; big = true; }; # Workaround for GNOME/gnome-system-monitor#342
  linux-firmware = { version = "≠20261224"; search = pin "c8885d2a398f53541d10ffc942829889bb43c941" "sha256-XLk/3XG8HewsCup96zvoSelliDgIY5J/uQJTBHFRLLk="; }; # Workaround to https://bugzilla.kernel.org/show_bug.cgi?id=222492
  little-a-map = any;
  losslesscut-bin.args = [ "--disable-networking" ];
  mark-applier = any;
  may-upgrade = any;
  meshtastic-url = any;
  minemap = any;
  mozjpeg-simple = any;
  nftables.patch = fetchpatch2 { url = "https://raw.githubusercontent.com/openwrt/openwrt/57522cbddc4ab9d46b58e30d4e34bd3acef95637/package/network/utils/nftables/patches/100-cache-filter-set-elements.patch"; hash = "sha256-utYsXY/YOtw19HUP0RY0mP5BSKgIAFYglOyxK1A3ay4="; }; # Workaround to https://bugzilla.netfilter.org/show_bug.cgi?id=1735
  nix-preview = any;
  nom-wrappers = any;
  off = any;
  office-hours = any;
  on-mains-power = any;
  onlyBinMan = any;
  picard.overlay = p: { preFixup = p.preFixup + "\nmakeWrapperArgs+=(--prefix PATH : ${makeBinPath [ resolved.rsgain ]})"; }; # NixOS/nixpkgs#255222
  pngquant-interactive = any;
  python39.search = import (fetchTarball "https://github.com/NixOS/nixpkgs/archive/f62d6734af4581af614cab0f2aa16bcecfc33c11.tar.gz") { overlays = [ ]; };
  pythonPackages.busylight-core.patch = ./library/assets/busylight-core_led-mask.patch;
  rssr = any;
  ruby_3_3.search = import (fetchTarball "https://github.com/NixOS/nixpkgs/archive/ab5c18fdedfc8f9bbc9d773f10a540790e2787a7.tar.gz") { overlays = [ ]; }; # Still required for parity with https://github.com/actions/jekyll-build-pages (EOL 2027-03-31)
  sort-domains = any;
  spf-check = any;
  spf-tree = any;
  tile-stitch = any;
  udo = any;
  udon = any;
  unln = any;
  vscode-extensions = namespaced {
    andrewkvalheim.monokai-achromatic-gray = any;
    bpruitt-goddard.mermaid-markdown-syntax-highlighting.search = open-vsx;
    compilouit.xkb.search = open-vsx;
    csstools.postcss.search = open-vsx;
    earshinov.permute-lines.search = open-vsx;
    earshinov.simple-alignment.search = open-vsx;
    eseom.nunjucks-template.search = open-vsx;
    exiasr.hadolint.search = open-vsx;
    fabiospampinato.vscode-highlight.search = open-vsx;
    flowtype.flow-for-vscode = { version = "≥2.2.1"; search = [ open-vsx vscode-marketplace ]; };
    jacobpfeifer.pfeifer-hurl.search = open-vsx;
    jnbt.vscode-rufo.search = open-vsx;
    joaompinto.vscode-graphviz.search = open-vsx;
    kdl-org.kdl.search = [ open-vsx vscode-marketplace ];
    kokakiwi.vscode-just.search = open-vsx;
    leighlondon.eml.search = [ open-vsx vscode-marketplace ];
    loriscro.super.search = open-vsx;
    mitchdenny.ecdc.search = open-vsx;
    ms-vscode.wasm-wasi-core.search = open-vsx;
    ronnidc.nunjucks.search = open-vsx;
    sissel.shopify-liquid.search = open-vsx;
    syler.sass-indented.search = open-vsx;
    sysoev.language-stylus.search = open-vsx;
    volkerdobler.insertnums.search = open-vsx;
    webfreak.advanced-local-formatters.search = open-vsx;
    ybaumes.highlight-trailing-white-spaces.search = open-vsx;
  };
  whipper.patch = [ ./library/assets/whipper_flac-level.patch ./library/assets/whipper_speed.patch ./library/assets/whipper_detect-tty.patch ];
  wireguard-vanity-address = any;
  ydotool.patch = ./library/assets/ydotool-engramish.patch; # Pending ReimuNotMoe/ydotool#177
  yubikey-touch-detector.overlay = y: {
    postPatch = y.postPatch or "" + ''substituteInPlace notifier/libnotify.go --replace-fail \
      'AppIcon: "yubikey-touch-detector"' \
      'AppIcon: "'"$out"'/share/icons/hicolor/128x128/apps/yubikey-touch-detector.png"'
    '';
  };
  zsh-abbr.condition = z: !z.meta.unfree;
  zsh-click = any;
}
