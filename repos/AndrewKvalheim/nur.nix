{ pkgs }:

let
  inherit (lib) hasPrefix warnIf;
  inherit (pkgs) callPackage fetchFromGitHub lib;

  isStable = hasPrefix "." lib.trivial.versionSuffix;
in
# Published as nur.repos.AndrewKvalheim (https://nur.nix-community.org/repos/andrewkvalheim/)
rec {
  hmModules = {
    xcompose = import ./library/xcompose.user.nix;
  };

  modules = {
    nixpkgs-issue-163080 = import ./library/nixpkgs-issue-163080.system.nix;
  };

  lib = {
    inherit (import ./library/utilities.lib.nix { inherit (pkgs) lib; })
      chebyshev
      chebyshevWithDomain
      contrastRatio
      linearRgbToRgb
      oklchToCss
      oklchToLinearRgb
      rgbToHex
      sgr
      uniqueBy;
  };

  "3mf-thumbnailer" = callPackage ./library/3mf-thumbnailer.pkg.nix { };
  ai-robots-txt = callPackage ./library/ai-robots-txt.pkg.nix { };
  apex = callPackage ./library/apex.pkg.nix { };
  atomdrift-scan = callPackage ./library/atomdrift-scan.pkg.nix { };
  blocky-ui = callPackage ./library/blocky-ui.pkg.nix { };
  buildJosmPlugin = callPackage ./library/buildJosmPlugin.fn.nix { inherit josm-plugin-build-env; };
  busyserve = callPackage ./library/busyserve.pkg.nix { };
  caddy-with-cache-geoip-route53 = pkgs.caddy.withPlugins {
    plugins = [
      "github.com/caddy-dns/route53@v1.6.3"
      "github.com/caddyserver/cache-handler@v0.16.0"
      "github.com/darkweak/storages/badger/caddy@v0.0.19"
      "github.com/davidscarth/caddy-geoip@v1.2.0"
    ];
    hash = {
      "2.11.9@1.27.4" = "sha256-Yji0/WCUHw8ShBKRmSt1QGqaV1ERm0sHcoKvvuMlFq8=";
      "2.11.9@1.27.5" = "sha256-e6TNlFjJ7uMre9RzqRgCgoG+1ZLlxXUL8Zv9X4dMr9Y=";
    }."${pkgs.caddy.version}@${pkgs.caddy.go.version}";
  };
  cc-icons-unicode = callPackage ./library/cc-icons-unicode.pkg.nix { };
  ch57x-keyboard-tool = callPackage ./library/ch57x-keyboard-tool.pkg.nix { };
  chunker = callPackage ./library/chunker.pkg.nix { };
  co2monitor = callPackage ./library/co2monitor.pkg.nix { };
  decompiler-mc = callPackage ./library/decompiler-mc.pkg.nix { };
  dmarc-report-notifier = callPackage ./library/dmarc-report-notifier.pkg.nix { };
  doh = callPackage ./library/doh.pkg.nix { };
  easy-timeline = callPackage ./library/easy-timeline.pkg.nix { };
  fastnbt-tools = callPackage ./library/fastnbt-tools.pkg.nix { };
  fediblockhole = callPackage ./library/fediblockhole.pkg.nix { };
  feedbin-tools = callPackage ./library/feedbin-tools.pkg.nix { };
  git-diff-image = callPackage ./library/git-diff-image.pkg.nix { };
  gpx-reduce = callPackage ./library/gpx-reduce.pkg.nix { };
  incremental-compress = callPackage ./library/incremental-compress.pkg.nix { };
  iptables_exporter = callPackage ./library/iptables_exporter.pkg.nix { };
  josm-imagery-used = callPackage ./library/josm-imagery-used.pkg.nix { inherit buildJosmPlugin; };
  josm-plugin-build-env = callPackage ./library/josm-plugin-build-env.pkg.nix { };
  journal-brief = callPackage ./library/journal-brief.pkg.nix { };
  little-a-map = callPackage ./library/little-a-map.pkg.nix { };
  mark-applier = callPackage ./library/mark-applier.pkg.nix { };
  meshtastic-url = (callPackage ./library/meshtastic-url.pkg.nix { });
  minemap = callPackage ./library/minemap.pkg.nix { };
  office-hours = callPackage ./library/office-hours.pkg.nix {
    python3 = pkgs.python3.override {
      packageOverrides = _: pythonPackages: with pythonPackages; {
        sunrisesunset =
          if (pythonPackages ? sunrisesunset) then
            warnIf isStable "Packaging of sunrisesunset is no longer necessary" sunrisesunset
          else
            buildPythonPackage rec {
              pname = "sunrisesunset";
              version = "1.0.2";
              src = fetchFromGitHub { owner = "cnobile2012"; repo = "sunrisesunset"; tag = "v${version}"; hash = "sha256-FvEhOClakdvPf5tNRHqvK/12TI6UN+d+NswW69JT1EA="; };
              format = "setuptools";
              pythonImportsCheck = [ "sunrisesunset" ];
            };
      };
    };
  };
  on-mains-power = callPackage ./library/on-mains-power.pkg.nix { };
  onlyBinMan = callPackage ./library/onlyBinMan.fn.nix { };
  pngquant-interactive = callPackage ./library/pngquant-interactive.pkg.nix { };
  rssr = callPackage ./library/rssr.pkg.nix { };
  sort-domains = callPackage ./library/sort-domains.pkg.nix { };
  spf-check = callPackage ./library/spf-check.pkg.nix { };
  spf-tree = callPackage ./library/spf-tree.pkg.nix { };
  tile-stitch = callPackage ./library/tile-stitch.pkg.nix { };
  udon = callPackage ./library/udon.pkg.nix { };
  wireguard-vanity-address = callPackage ./library/wireguard-vanity-address.pkg.nix { };
}
