# NUR (Nix User Repository) package exports, and the single package list:
# the host overlay in ./default.nix is built from this file.
# See: https://nur.nix-community.org/documentation/
{pkgs}: let
  pcre1 = pkgs.callPackage ./pcre1 {};

  # Craft App Suite apps share craft-apps/builder.nix. Attribute names come from
  # builtins only, so the overlay can import this file without recursing into pkgs.
  craftBuilder = pkgs.callPackage ./craft-apps/builder.nix {};
  craftApps = import ./craft-apps/apps.nix;
  craftPackages = builtins.listToAttrs (map (upstream: {
    name = "${upstream}-bin";
    value = craftBuilder upstream craftApps.${upstream};
  }) (builtins.attrNames craftApps));
in
  craftPackages
  // {
    antigravity-tools-bin = pkgs.callPackage ./antigravity-tools-bin {};
    dikte-bin = pkgs.callPackage ./dikte-bin {pcre = pcre1;};
    manrope = pkgs.callPackage ./manrope {};
    inherit pcre1;
    mempalace = pkgs.python3Packages.callPackage ./mempalace {};
    mister-download-manager-bin = pkgs.callPackage ./mister-download-manager-bin {};
    munder-difflin-bin = pkgs.callPackage ./munder-difflin-bin {};
    orca-bin = pkgs.callPackage ./orca-bin {};
    openfortigui = pkgs.callPackage ./openfortigui {};
    prince-bin = pkgs.callPackage ./prince-bin {};
    zed-preview-bin = pkgs.callPackage ./zed-preview-bin {};
  }
