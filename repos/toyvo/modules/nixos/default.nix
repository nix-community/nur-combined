{
  # NixOS modules, importable individually from system configurations.
  # Modules declare their own dependent-module `imports`; configurations
  # import only what they use. Layout mirrors the groups below: core OS
  # modules stay flat, everything else lives in a group directory.
  #
  # my-module = ./my-module;

  # Core OS
  boot = ./boot.nix;
  ids = ./ids.nix;
  nix-ld = ./nix-ld.nix;
  podman = ./podman.nix;
  system = ./system.nix;
  tmpfiles = ./tmpfiles.nix;

  # Network
  networking = ./network/networking.nix;
  netbird = ./network/netbird.nix;

  # Desktop
  cosmic = ./desktop/cosmic.nix;
  gaming = ./desktop/gaming.nix;
  kanata = ./desktop/kanata.nix;

  # Services
  llama-server = ./services/llama-server.nix;
  minecraft = ./services/minecraft.nix;
  odysseus = ./services/odysseus.nix;
  ollama = ./services/ollama.nix;
  protonmail-bridge = ./services/protonmail-bridge.nix;
  signal-cli = ./services/signal-cli.nix;
  syncthing = ./services/syncthing.nix;
  vintagestory = ./services/vintagestory.nix;

  # Containers (game servers on oracle-cloud)
  minecraft-container = ./containers/minecraft.nix;
  terraria-container = ./containers/terraria.nix;
  vintagestory-container = ./containers/vintagestory.nix;
  # Legacy snake_case aliases for the container keys above.
  minecraft_container = ./containers/minecraft.nix;
  terraria_container = ./containers/terraria.nix;
  vintagestory_container = ./containers/vintagestory.nix;

  # Host monitoring agents
  monitoring = ./monitoring/default.nix;
  internet = ./monitoring/internet.nix;
  loki = ./monitoring/loki.nix;
  prometheus = ./monitoring/prometheus.nix;
  tempo = ./monitoring/tempo.nix;

  # k3s cluster (core + shared edge/storage plumbing + apps)
  k3s = ./k3s/default.nix;
  k3s-edge = ./k3s/edge.nix;
  k3s-storage = ./k3s/storage.nix;
  k3s-traefik-middlewares = ./k3s/traefik-middlewares.nix;
  k3s-authentik = ./k3s/authentik.nix;
  k3s-homepage = ./k3s/homepage.nix;
  k3s-homeassistant = ./k3s/homeassistant.nix;
  k3s-immich = ./k3s/immich.nix;
  k3s-jellyfin = ./k3s/jellyfin.nix;
  k3s-monitoring = ./k3s/monitoring.nix;
  k3s-nextcloud = ./k3s/nextcloud.nix;
  k3s-office = ./k3s/office.nix;
  k3s-starr = ./k3s/starr.nix;
}
