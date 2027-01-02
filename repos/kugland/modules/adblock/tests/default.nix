# Runs the filter on a small blocklist, and checks what ends up in /etc/hosts
# and in the unbound config.
{ pkgs }:
let
  inherit (pkgs) lib;

  blocklistPackage =
    pkgs.runCommand "fake-blocklist"
      {
        outputs = [
          "out"
          "ads"
          "gambling"
        ];
        adsHosts = ''
          # Title: a comment
          127.0.0.1 localhost
          ::1 localhost
          0.0.0.0 0.0.0.0

          0.0.0.0 tracker.example.net # a trailing comment
          0.0.0.0 ads.example.com
          0.0.0.0 eu.ads.example.com
          0.0.0.0 notads.example.com
          0.0.0.0 shopify.com
          0.0.0.0 cdn.shopify.com
          0.0.0.0 notshopify.com
          0.0.0.0 shopify.com.example.org
        '';
        gamblingHosts = ''
          0.0.0.0 bet.example.org
          0.0.0.0 a.b.bet.example.org
          0.0.0.0 ads.example.com
        '';
      }
      ''
        mkdir -p $out $ads $gambling
        printf %s "$adsHosts" > $ads/hosts
        printf %s "$gamblingHosts" > $gambling/hosts
      '';

  blockedHosts = [
    "a.b.bet.example.org"
    "ads.example.com"
    "bet.example.org"
    "eu.ads.example.com"
    "notads.example.com"
    "notshopify.com"
    "shopify.com.example.org"
    "tracker.example.net"
  ];

  # Without the subdomains of other blocked hosts, which their zones cover.
  blockedZones = lib.subtractLists [
    "a.b.bet.example.org"
    "eu.ads.example.com"
  ] blockedHosts;

  inherit
    (import "${pkgs.path}/nixos/lib/eval-config.nix" {
      system = null;
      modules = [
        ../.
        {
          nixpkgs.pkgs = pkgs;
          system.stateVersion = lib.trivial.release;
          services.unbound.enable = true;
          networking.adblock = {
            enable = true;
            inherit blocklistPackage;
            recipe = [
              "ads"
              "gambling"
            ];
            allowedHosts = [ "shopify.com" ];
          };
        }
      ];
    })
    config
    ;
in
{
  adblock-filter =
    pkgs.runCommand "adblock-filter-check"
      {
        nativeBuildInputs = [ pkgs.unbound ];
        hosts = config.environment.etc.hosts.source;
        expectedHosts = lib.concatMapStrings (host: "0.0.0.0 ${host}\n") blockedHosts;
        expectedZones = lib.concatMapStrings (
          host: "local-zone: \"${host}.\" always_refuse\n"
        ) blockedZones;
        unboundConf = ''
          server:
            chroot: ""
            username: ""
            pidfile: ""
          ${lib.concatMapStrings (
            file: "  include: \"${file}\"\n"
          ) config.services.unbound.settings.server.include}
        '';
        includes = config.services.unbound.settings.server.include;
      }
      ''
        fail() { echo "FAIL: $*" >&2; exit 1; }

        diff -u <(printf %s "$expectedHosts") <(grep '^0\.0\.0\.0' $hosts) || fail "/etc/hosts"
        diff -u <(printf %s "$expectedZones") <(cat $includes) || fail "unbound zones"

        printf %s "$unboundConf" > unbound.conf
        echo "  directory: \"$PWD\"" >> unbound.conf
        unbound-checkconf unbound.conf > log 2>&1 || { cat log >&2; fail "unbound rejects the config"; }
        if grep warning log >&2; then fail "unbound warns about the config"; fi
        touch $out
      '';
}
