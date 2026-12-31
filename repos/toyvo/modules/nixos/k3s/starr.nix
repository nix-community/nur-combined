{
  # Starr app stack: one module per app under ./starr/, each gated by its
  # own `nixcfg.k3sStarr.<app>.enable` option. Importing this file pulls in
  # every app module; enable per-app in the host config.
  imports = [
    ./starr/prowlarr.nix
    ./starr/sonarr.nix
    ./starr/lidarr.nix
    ./starr/radarr.nix
    ./starr/readarr.nix
    ./starr/bazarr.nix
    ./starr/flaresolverr.nix
    ./starr/qbittorrent.nix
  ];
}
