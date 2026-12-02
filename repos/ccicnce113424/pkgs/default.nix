{
  pkgs ? import <nixpkgs> { },
  lib ? pkgs.lib,
}:
let
  fetchedSrc = pkgs.callPackage ../_sources/generated.nix { };
  stableVersion = src: lib.removePrefix "v" src.version;
  unstableVersion = src: ver: "${toString ver}-unstable-${src.date}";
  modules = import ../modules/module-list.nix;
in
lib.makeScope pkgs.newScope (
  self:
  {
    # keep-sorted start block=yes newline_separated=yes
    algermusicplayer = self.callPackage ./algermusicplayer { inherit fetchedSrc; };

    avm = self.callPackage ./avm { };

    daed = self.callPackage ./daed/package.nix { };

    dav2d = self.callPackage ./dav2d/package.nix { };

    doona-lite = self.doona-web.override { isLite = true; };

    doona-web = self.callPackage ./doona-web/package.nix { };

    dorion-git =
      let
        info = lib.importJSON ./dorion-git/src-info.json;
      in
      self.callPackage ./dorion-git {
        inherit (info) hash upstreamVersion;
        cefInfo = info.cef;
        sources = fetchedSrc.dorion-git;
      };

    dxvk-gplall-bin-w32 = self.callPackage ./dxvk-gplall-bin rec {
      sources = fetchedSrc.dxvk-gplall;
      inherit (sources) version;
      sourceRoot = "x32";
    };

    dxvk-gplall-bin-w64 = self.callPackage ./dxvk-gplall-bin rec {
      sources = fetchedSrc.dxvk-gplall;
      inherit (sources) version;
      sourceRoot = "x64";
    };

    enimul = self.callPackage ./enimul/package.nix { };

    fast-nix-gc = self.callPackage ./fast-nix-gc rec {
      sources = fetchedSrc.fast-nix-gc;
      version = unstableVersion sources 0;
    };

    flake-linter = self.callPackage ./flake-linter rec {
      sources = fetchedSrc.flake-linter;
      version = unstableVersion sources 0;
    };

    fxz =
      let
        sources = fetchedSrc.fxz;
      in
      pkgs.xz.overrideAttrs (
        _final: prev: {
          pname = "fxz";
          version = unstableVersion sources 0;
          inherit (sources) src;
          postPatch = null;
          nativeBuildInputs = [ pkgs.autoreconfHook ];
          passthru = (prev.passthru or { }) // {
            # Versions are tracked by nvfetcher (`just nvf`); the inherited xz updater does not apply.
            updateScript = null;
          };
          meta = prev.meta // {
            pkgConfigModules = [ "libflzma" ];
          };
        }
      );

    gaze = self.callPackage ./gaze/package.nix { };

    gaze-cinnamon-extension = self.callPackage ./gaze-cinnamon-extension/package.nix { };

    gaze-gnome-extension = self.callPackage ./gaze-gnome-extension/package.nix { };

    gaze-gui = self.callPackage ./gaze-gui/package.nix { };

    gaze-kcm = self.callPackage ./gaze-kcm/package.nix { };

    gxvk-w32 = pkgs.pkgsCross.mingw-msvcrt-i686.callPackage ./gxvk/package.nix {
      # Update scripts run on the host; the cross set's nix-update pulls a
      # nix-prefetch-git that refuses to evaluate for i686-windows.
      inherit (pkgs) nix-update-script;
    };

    honk-core = self.callPackage ./honk-core/package.nix { };

    jj-lsp = self.callPackage ./jj-lsp rec {
      sources = fetchedSrc.jj-lsp;
      inherit (sources) version;
    };

    kanzi-cpp = self.callPackage ./kanzi-cpp/package.nix { };

    kanzi-go = self.callPackage ./kanzi-go/package.nix { };

    kikoflu = self.callPackage ./kikoflu rec {
      sources = fetchedSrc.kikoflu;
      version = stableVersion sources;
      pubspecLock = lib.importJSON ./kikoflu/pubspec.lock.json;
      gitHashes = lib.importJSON ./kikoflu/git-hashes.json;
    };

    krunner-fd-plugin = self.callPackage ./krunner-fd-plugin rec {
      sources = fetchedSrc.krunner-fd-plugin;
      version = unstableVersion sources 0;
    };

    krunner-zed = self.callPackage ./krunner-zed rec {
      sources = fetchedSrc.krunner-zed;
      version = stableVersion sources;
    };

    liblhdcv5 = self.callPackage ./liblhdcv5/package.nix { };

    linux-enable-ir-emitter = self.callPackage ./linux-enable-ir-emitter rec {
      sources = fetchedSrc.linux-enable-ir-emitter;
      version = sources.version;
    };

    loveiwara = self.callPackage ./loveiwara rec {
      sources = fetchedSrc.loveiwara;
      version = stableVersion sources;
      pubspecLock = lib.importJSON ./loveiwara/pubspec.lock.json;
      gitHashes = lib.importJSON ./loveiwara/git-hashes.json;
    };

    lxgw-wenkai-gb = self.callPackage ./lxgw-wenkai-gb/package.nix { };

    lyrica = self.callPackage ./lyrica {
      sources = fetchedSrc.lyrica;
    };

    nix-auth = self.callPackage ./nix-auth rec {
      inherit (lib.importJSON ./nix-auth/src-info.json) hash;
      sources = fetchedSrc.nix-auth;
      version = unstableVersion sources 0;
    };

    ntfsprogs-plus = self.callPackage ./ntfsprogs-plus {
      sources = fetchedSrc.ntfsprogs-plus;
    };

    open-orpheus = self.callPackage ./open-orpheus-dev/package.nix { };

    open-orpheus-dev = self.callPackage ./open-orpheus-dev {
      inherit (lib.importJSON ./open-orpheus-dev/src-info.json) hash;
      sources = fetchedSrc.open-orpheus-dev;
    };

    pilinara = self.callPackage ./pilinara rec {
      sources = fetchedSrc.pilinara;
      inherit (sources) version;
      srcInfo = lib.importJSON ./pilinara/src-info.json;
      pubspecLock = lib.importJSON ./pilinara/pubspec.lock.json;
      gitHashes = lib.importJSON ./pilinara/git-hashes.json;
    };

    piliplus = self.callPackage ./piliplus rec {
      sources = fetchedSrc.piliplus;
      inherit (sources) version;
      srcInfo = lib.importJSON ./piliplus/src-info.json;
      pubspecLock = lib.importJSON ./piliplus/pubspec.lock.json;
      gitHashes = lib.importJSON ./piliplus/git-hashes.json;
    };

    pipewire-bluez5-lhdc-git = self.callPackage ./pipewire-bluez5-lhdc-git rec {
      sources = fetchedSrc.pipewire-bluez5-lhdc-git;
      version = unstableVersion sources "1.7";
    };

    pipewire-bluez5-lhdc-jd-git = self.callPackage ./pipewire-bluez5-lhdc-jd-git rec {
      sources = fetchedSrc.pipewire-bluez5-lhdc-jd-git;
      version = unstableVersion sources "1.7";
    };

    pixes = self.callPackage ./pixes rec {
      sources = fetchedSrc.pixes;

      version = stableVersion sources;

      pubspecLock = lib.importJSON ./pixes/pubspec.lock.json;
      gitHashes = lib.importJSON ./pixes/git-hashes.json;
    };

    pixes-git = self.callPackage ./pixes rec {
      sources = fetchedSrc.pixes-git;
      version = unstableVersion sources self.pixes.version;
      pubspecLock = lib.importJSON ./pixes/git/pubspec.lock.json;
      gitHashes = lib.importJSON ./pixes/git/git-hashes.json;
      updateScript = [ ./pixes/update-git.sh ];
    };

    pwasio = self.callPackage ./pwasio rec {
      sources = fetchedSrc.pwasio;
      version = unstableVersion sources 0;
    };

    qpxtool = self.callPackage ./qpxtool/package.nix { };

    rayburst = self.callPackage ./rayburst/package.nix { };

    rayburst-beta = self.callPackage ./rayburst rec {
      inherit (lib.importJSON ./rayburst/src-info.json) hash;
      sources = fetchedSrc.rayburst-beta;
      version = stableVersion sources;
    };

    reboot-to-windows = self.callPackage ./reboot-to-windows rec {
      sources = fetchedSrc.reboot-to-windows;
      version = unstableVersion sources 0;
    };

    rustLibVendorSrc = self.callPackage ./rust-lib-vendor-src/rust-lib-vendor-src.nix {
      inherit (pkgs.rustPlatform) rustLibSrc;
    };

    shijima-qt = self.callPackage ./shijima-qt { };

    splayer-kde-bar-lyc = self.callPackage ./splayer-kde-bar-lyc {
      sources = fetchedSrc.splayer-kde-bar-lyc;
    };

    splayer-next = self.callPackage ./splayer-next-dev/package.nix { };

    splayer-next-dev = self.callPackage ./splayer-next-dev {
      inherit (lib.importJSON ./splayer-next-dev/src-info.json) hash;
      sources = fetchedSrc.splayer-next-dev;
    };

    svt-av1-essential = self.callPackage ./svt-av1-essential rec {
      sources = fetchedSrc.svt-av1-essential;
      version = stableVersion sources;
    };

    svt-av1-hdr = self.callPackage ./svt-av1-shared rec {
      sources = fetchedSrc.svt-av1-hdr;
      version = stableVersion sources;
    };

    udfclient = self.callPackage ./udfclient/package.nix { };

    uosc-danmaku-git = pkgs.mpvScripts.callPackage ./uosc-danmaku-git/default.nix rec {
      sources = fetchedSrc.uosc-danmaku-git;
      version = unstableVersion sources pkgs.mpvScripts.uosc-danmaku.version;
    };

    waywallen-bin = self.callPackage ./waywallen-bin rec {
      sources = fetchedSrc.waywallen-bin;
      inherit (sources) version;
    };

    waywallen-display-bin = self.callPackage ./waywallen-display-bin rec {
      sources = fetchedSrc.waywallen-display-bin;
      inherit (sources) version;
    };

    zhuque = self.callPackage ./zhuque/package.nix { };

    # keep-sorted end
  }
  // modules
)
