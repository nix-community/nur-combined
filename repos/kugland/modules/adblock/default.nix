{
  pkgs,
  lib,
  config,
  ...
}:
let
  cfg = config.networking.adblock;

  # The blocklist is filtered when this derivation is built, not during evaluation. Reading the
  # lists with builtins.readFile would be import-from-derivation, and processing hundreds of
  # thousands of lines in Nix is slow.
  blocklist =
    pkgs.runCommandLocal "adblock"
      {
        recipes = map (list: "${cfg.blocklistPackage.${list}}/hosts") cfg.recipe;
        allowedHosts = lib.concatStringsSep " " cfg.allowedHosts;
        nativeBuildInputs = [ pkgs.gawk ];
      }
      ''
        mkdir -p $out
        # Keep "0.0.0.0 <host>" entries, strip trailing comments, and drop hosts that are
        # allowed, either exactly or as a subdomain of an allowed host. The lists overlap, hence -u.
        awk -v allowed="$allowedHosts" '
          BEGIN { n = split(allowed, allow, " ") }
          /^0\.0\.0\.0 / {
            host = substr($0, 9)
            sub(/ *#.*$/, "", host)
            if (host == "0.0.0.0") next
            for (i = 1; i <= n; i++) {
              b = allow[i]
              if (host == b) next
              if (length(host) > length(b) && substr(host, length(host) - length(b)) == "." b) next
            }
            print host
          }
        ' $recipes | LC_ALL=C sort -u > blocked

        # Start with a newline: /etc/hosts is a plain concatenation of networking.hostFiles, and
        # the file before this one may not end with a newline.
        { echo; sed 's/^/0.0.0.0 /' blocked; } > $out/hosts

        # A local-zone also covers the subdomains of its host, so leave out the hosts that have a
        # blocked parent. Each zone takes memory in unbound, and the lists have many of these.
        awk '
          NR == FNR { blocked[$0]; next }
          {
            parent = $0
            while (i = index(parent, ".")) {
              parent = substr(parent, i + 1)
              if (parent in blocked) next
            }
            print "local-zone: \"" $0 ".\" always_refuse"
          }
        ' blocked blocked > $out/unbound.conf
      '';
in
{
  options.networking.adblock = {
    enable = lib.mkEnableOption "Enable hosts ad-blocking";
    recipe = lib.mkOption {
      type = lib.types.listOf (
        lib.types.enum [
          "ads"
          "fakenews"
          "gambling"
          "porn"
          "social"
        ]
      );
      default = [ "ads" ];
      example = [
        "ads"
        "gambling"
        "porn"
      ];
      description = ''
        The blocklist recipe to use. This will determine which hosts are blocked.
        The blocklists are provided by StevenBlack's hosts project.
      '';
    };
    blocklistPackage = lib.mkPackageOption pkgs "stevenblack-blocklist" {
      default = [ "stevenblack-blocklist" ];
      example = "pkgs.unstable.stevenblack-blocklist";
    };
    allowedHosts = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = ''
        A list of hosts to allow even if they are in the blocklist. This is useful
        for allowing certain hosts that are commonly blocked but you want to access.

        Note: any subdomain of the allowed hosts will also be allowed.
      '';
      example = [
        "myshopify.com"
        "shopify.com"
      ];
    };
    extraHosts.enable = (lib.mkEnableOption "Add ad-blocking entries to /etc/hosts") // {
      default = true;
    };
    unbound.enable = (lib.mkEnableOption "Add ad-blocking entries to unbound config") // {
      default = config.services.unbound.enable;
    };
  };
  config = lib.mkIf config.networking.adblock.enable {
    networking.hostFiles = lib.mkIf cfg.extraHosts.enable [ "${blocklist}/hosts" ];
    services.unbound.settings.server.include = lib.mkIf cfg.unbound.enable [
      "${blocklist}/unbound.conf"
    ];
  };
}
