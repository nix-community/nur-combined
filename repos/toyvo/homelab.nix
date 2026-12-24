# map of hostname to services or other information for said hostname
{
  router = {
    ip = "10.1.0.1";
    # Ethernet
    mac = "7c:2b:e1:13:0e:1d";
    # other ethernet ports
    # mac = "7c:2b:e1:13:0e:1e";
    # mac = "7c:2b:e1:13:0e:1f";
    # mac = "7c:2b:e1:13:0e:20";
    services.technitium = {
      port = 5380;
      subdomain = "dns";
      displayName = "Technitium DNS";
      description = "DNS Server with Threat Detection";
      category = "Router";
      icon = "sh-technitium";
      widget = {
        type = "technitium";
        # Direct internal address: this is a server-side call from
        # homepage-dashboard, not a browser request, so it can't complete
        # authentik's forward_auth login redirect and would otherwise just
        # get the login page's HTML back instead of API data.
        url = "http://10.1.0.1:5380";
        # v2 Technitium widget authenticates with `key` only
        # (?token={key}); username/password fields are ignored.
        key = "{{HOMEPAGE_VAR_TECHNITIUM_API_KEY}}";
      };
    };
  };
  omada = {
    ip = "10.1.0.2";
    # Ethernet
    mac = "10:27:f5:bd:04:97";
    # port not configured through nix
    services.omada = {
      port = 443;
      selfSigned = true;
      displayName = "Omada";
      description = "Omada Controller UI";
      category = "Omada";
      icon = "sh-omada";
      widget = {
        type = "omada";
        url = "https://omada.diekvoss.net";
        username = "{{HOMEPAGE_VAR_OMADA_USERNAME}}";
        password = "{{HOMEPAGE_VAR_OMADA_PASSWORD}}";
        site = "Diekvoss Home";
      };
    };
  };
  nas = {
    ip = "10.1.0.3";
    # Ethernet
    mac = "30:9c:23:ad:79:43";
    services = {
      homepage = {
        port = 8082;
        subdomain = "@";
        # Served from k3s via Traefik.. Caddy fails over
        # across both servers; port kept as fallback documentation.
        upstreams = [
          "10.1.0.3:30080"
          "10.1.0.12:30080"
        ];
        description = "Hosted Services UI";
        category = "Nas";
        icon = "sh-homepage";
      };
      ollama = {
        port = 11434;
        # TODO: load balance with the mac mini, though this is much slower due to the gpu in the machine
        subdomain = "slollama";
        category = "Nas";
        displayName = "Ollama";
        description = "Ollama API (Slower)";
        icon = "sh-ollama";
      };
      discord_bot = {
        port = 8080;
        subdomain = "@";
        domain = "toyvo.dev";
        description = "Discord Bot";
        category = "Nas";
        displayName = "Discord Bot UI";
      };
      forgejo = {
        port = 3000;
        subdomain = "git";
        domain = "toyvo.dev";
        # git clients need direct access; forgejo handles its own auth
        forwardAuthGate = false;
        displayName = "Forgejo";
        description = "Git Hosting";
        category = "Nas";
        icon = "sh-forgejo";
      };
      knot = {
        port = 5555;
        subdomain = "knot";
        domain = "toyvo.dev";
        # ATProto clients/relays need direct access; knot handles its own auth
        forwardAuthGate = false;
        displayName = "Tangled Knot";
        description = "Git Hosting (AT Protocol)";
        category = "Nas";
        icon = "sh-git";
      };
      spindle = {
        port = 6555;
        subdomain = "spindle";
        domain = "toyvo.dev";
        forwardAuthGate = false;
        displayName = "Tangled Spindle";
        description = "CI for Tangled (AT Protocol)";
        category = "Nas";
        # no icon: selfh.st has no tangled/spindle glyph
      };
      cockpit = {
        port = 9091;
        selfSigned = true;
        displayName = "Cockpit";
        description = "Server Management";
        category = "Nas";
        icon = "sh-cockpit";
      };
      nix-serve = {
        port = 5000;
        subdomain = "cache";
        domain = "toyvo.dev";
        forwardAuthGate = false;
        displayName = "Nix Cache";
        description = "Binary Cache";
        category = "Nas";
        icon = "sh-nixos";
      };
      hermes_agent = {
        port = 8642;
        subdomain = "hermes-agent";
        displayName = "Hermes Agent";
        description = "Gateway API";
        category = "Nas";
        icon = "sh-hermes";
      };
      hermes_dashboard = {
        port = 9119;
        subdomain = "hermes";
        # Dashboard does native OIDC against Authentik itself, so skip the
        # forward-auth gate (avoids a double login).
        forwardAuthGate = false;
        displayName = "Hermes Dashboard";
        description = "Agent Dashboard";
        category = "Nas";
        icon = "sh-hermes";
      };
    };
  };
  framework = {
    ip = "10.1.0.17";
    # ethernet
    mac = "9c:bf:0d:01:e6:0d";
    # wifi
    # mac = "22:c7:b7:70:a9:ff";
    services.llama = {
      port = 9931;
      subdomain = "llama";
      # API clients (pi) can't complete the authentik forward-auth login
      # flow, so the inference API stays ungated (LAN-only domain).
      forwardAuthGate = false;
      displayName = "llama-server";
      description = "Local LLM router (Strix Halo)";
      category = "Framework";
      icon = "sh-llama";
    };
  };
  immich = {
    ip = "10.200.0.12";
    services.immich = {
      port = 2283;
      # Served from k3s via Traefik (cut over 2026-11-14). Keeps the old
      # container IP documented for rollback; edge route is gone.
      upstreams = [
        "10.1.0.3:30080"
        "10.1.0.12:30080"
      ];
      # has oauth configured with authentik
      forwardAuthGate = false;
      displayName = "Immich";
      description = "Photo Management";
      category = "Media";
      icon = "sh-immich";
      widget = {
        type = "immich";
        url = "https://immich.diekvoss.net";
        key = "{{HOMEPAGE_VAR_IMMICH_API_KEY}}";
        version = "2";
      };
    };
  };
  nextcloud = {
    ip = "10.200.0.10";
    services = {
      nextcloud = {
        port = 80;
        # Served from k3s via Traefik (cut over 2026-11-14). Keeps the old
        # container IP documented for rollback; edge route is gone.
        upstreams = [
          "10.1.0.3:30080"
          "10.1.0.12:30080"
        ];
        displayName = "Nextcloud";
        description = "Cloud Storage";
        category = "Nextcloud";
        icon = "sh-nextcloud";
        widget = {
          type = "nextcloud";
          # Public hostname (like the container's old direct URL, the
          # container IP dies with the retired container service).
          url = "https://nextcloud.diekvoss.net";
          username = "{{HOMEPAGE_VAR_NEXTCLOUD_USERNAME}}";
          password = "{{HOMEPAGE_VAR_NEXTCLOUD_PASSWORD}}";
        };
      };
      # Collabora retired with the container 2026-11-14 (dropped in favor
      # of a future OnlyOffice integration); no k8s replacement.
    };
  };
  home-assistant = {
    ip = "10.200.0.8";
    services.home-assistant = {
      port = 8123;
      # Served from k3s via Traefik (plan step: flip). Forward-auth unchanged.
      upstreams = [
        "10.1.0.3:30080"
        "10.1.0.12:30080"
      ];
      displayName = "Home Assistant";
      description = "Home Automation";
      category = "Home Assistant";
      icon = "sh-home-assistant";
      widget = {
        type = "homeassistant";
        # Served from k3s (flipped 2026-10-28).
        url = "https://home-assistant.diekvoss.net";
        key = "{{HOMEPAGE_VAR_HOMEASSISTANT_API_KEY}}";
      };
    };
  };
  jellyfin = {
    ip = "10.200.0.6";
    services.jellyfin = {
      port = 8096;
      # Served from k3s via Traefik (cut over 2026-11-14). Keeps the old
      # container IP documented for rollback; edge route is gone.
      upstreams = [
        "10.1.0.3:30080"
        "10.1.0.12:30080"
      ];
      # has ldap configured with authentik
      forwardAuthGate = false;
      displayName = "Jellyfin";
      description = "Media Server";
      category = "Jellyfin";
      icon = "sh-jellyfin";
      widget = {
        type = "jellyfin";
        url = "https://jellyfin.diekvoss.net";
        key = "{{HOMEPAGE_VAR_JELLYFIN_API_KEY}}";
      };
    };
  };
  monitoring = {
    ip = "10.200.0.4";
    services = {
      grafana = {
        port = 3000;
        # Served from k3s via Traefik (cut over 2026-11-16). Setting
        # upstreams (any non-null value) excludes this service from edge
        # route generation — same host can't have two routers (nextcloud
        # and office both learned this the hard way). Keeps the old
        # container IP documented for rollback.
        upstreams = [
          "10.200.0.4:3000"
        ];
        displayName = "Grafana";
        description = "Observability Dashboards";
        category = "Monitoring";
        icon = "sh-grafana";
      };
    };
  };
  authentik = {
    ip = "10.200.0.16";
    services.authentik = {
      port = 9000;
      subdomain = "auth";
      forwardAuthGate = false;
      # Served from k3s via Traefik (cut over 2026-11-16). Setting
      # upstreams (any non-null value) excludes this service from edge
      # route generation — same host can't have two routers (nextcloud
      # and office both learned this the hard way). Keeps the old
      # container IP documented for rollback.
      upstreams = [
        "10.200.0.16:9000"
      ];
      displayName = "Authentik";
      description = "Identity Provider";
      category = "Infrastructure";
      icon = "si:authentik";
    };
  };
  starr = {
    ip = "10.200.0.2";
    services = {
      bazarr = {
        port = 6767;
        # Served from k3s via Traefik.. Same shape as Readarr.
        upstreams = [
          "10.1.0.3:30080"
          "10.1.0.12:30080"
        ];
        displayName = "Bazarr";
        description = "Subtitle Manager";
        # API consumers (*arrs) can't complete the forward-auth login flow;
        # Bazarr handles its own auth (login + API keys), like forgejo.
        forwardAuthGate = false;
        category = "Starr";
        icon = "sh-bazarr";
        widget = {
          type = "bazarr";
          # Direct internal address; see technitium widget comment above.
          url = "http://10.200.0.2:6767";
          key = "{{HOMEPAGE_VAR_BAZARR_API_KEY}}";
        };
      };
      flaresolverr = {
        port = 8191;
        # Served from k3s via Traefik.. Stateless; no seed.
        upstreams = [
          "10.1.0.3:30080"
          "10.1.0.12:30080"
        ];
        displayName = "FlareSolverr";
        description = "Cloudflare Bypass";
        # API consumers (*arrs) can't complete the forward-auth login flow;
        # FlareSolverr is a proxy for prowlarr to bypass cloudflare
        forwardAuthGate = false;
        category = "Starr";
        icon = "sh-flaresolverr";
      };
      lidarr = {
        port = 8686;
        # Served from k3s via Traefik.. Same shape as Sonarr.
        upstreams = [
          "10.1.0.3:30080"
          "10.1.0.12:30080"
        ];
        displayName = "Lidarr";
        description = "Music Manager";
        # API consumers (*arrs) can't complete the forward-auth login flow;
        # Lidarr handles its own auth (login + API keys), like forgejo.
        forwardAuthGate = false;
        category = "Starr";
        icon = "sh-lidarr";
        widget = {
          type = "lidarr";
          # Direct internal address; see technitium widget comment above.
          url = "http://10.200.0.2:8686";
          key = "{{HOMEPAGE_VAR_LIDARR_API_KEY}}";
        };
      };
      prowlarr = {
        port = 9696;
        # Served from k3s via Traefik.. Same shape as homepage.
        upstreams = [
          "10.1.0.3:30080"
          "10.1.0.12:30080"
        ];
        displayName = "Prowlarr";
        description = "Indexer Manager";
        # API consumers (*arrs) can't complete the forward-auth login flow;
        # Prowlarr handles its own auth (login + API keys), like forgejo.
        forwardAuthGate = false;
        category = "Starr";
        icon = "sh-prowlarr";
        widget = {
          type = "prowlarr";
          # Public hostname (like jellyfin): the container address dies
          # with the retired container service; this follows the Caddy flip.
          url = "https://prowlarr.diekvoss.net";
          key = "{{HOMEPAGE_VAR_PROWLARR_API_KEY}}";
        };
      };
      radarr = {
        port = 7878;
        # Served from k3s via Traefik.. Same shape as Sonarr.
        upstreams = [
          "10.1.0.3:30080"
          "10.1.0.12:30080"
        ];
        displayName = "Radarr";
        description = "Movie Manager";
        # API consumers (*arrs) can't complete the forward-auth login flow;
        # Radarr handles its own auth (login + API keys), like forgejo.
        forwardAuthGate = false;
        category = "Starr";
        icon = "sh-radarr";
        widget = {
          type = "radarr";
          # Direct internal address; see technitium widget comment above.
          url = "http://10.200.0.2:7878";
          key = "{{HOMEPAGE_VAR_RADARR_API_KEY}}";
        };
      };
      readarr = {
        port = 8787;
        # Served from k3s via Traefik.. Same shape as Radarr.
        upstreams = [
          "10.1.0.3:30080"
          "10.1.0.12:30080"
        ];
        displayName = "Readarr";
        description = "EBook/Audiobook Manager";
        # API consumers (*arrs) can't complete the forward-auth login flow;
        # Readarr handles its own auth (login + API keys), like forgejo.
        forwardAuthGate = false;
        category = "Starr";
        icon = "sh-readarr";
        widget = {
          type = "readarr";
          # Direct internal address; see technitium widget comment above.
          url = "http://10.200.0.2:8787";
          key = "{{HOMEPAGE_VAR_READARR_API_KEY}}";
        };
      };
      sonarr = {
        port = 8989;
        # Served from k3s via Traefik.. Same shape as Prowlarr.
        upstreams = [
          "10.1.0.3:30080"
          "10.1.0.12:30080"
        ];
        displayName = "Sonarr";
        description = "TV Show Manager";
        # API consumers (*arrs) can't complete the forward-auth login flow;
        # Sonarr handles its own auth (login + API keys), like forgejo.
        forwardAuthGate = false;
        category = "Starr";
        icon = "sh-sonarr";
        widget = {
          type = "sonarr";
          # Direct internal address; see technitium widget comment above.
          url = "http://10.200.0.2:8989";
          key = "{{HOMEPAGE_VAR_SONARR_API_KEY}}";
        };
      };
      qbittorrent = {
        port = 4080;
        # Served from k3s via Traefik (plan step: flip). VPN-isolated pod; same shape.
        upstreams = [
          "10.1.0.3:30080"
          "10.1.0.12:30080"
        ];
        displayName = "qBittorrent";
        description = "Torrent Client";
        category = "Starr";
        icon = "sh-qbittorrent";
        widget = {
          type = "qbittorrent";
          # Direct internal address; see technitium widget comment above.
          url = "http://10.200.0.2:4080";
          username = "{{HOMEPAGE_VAR_QBITTORRENT_USERNAME}}";
          password = "{{HOMEPAGE_VAR_QBITTORRENT_PASSWORD}}";
        };
      };
    };
  };
  canon-printer = {
    ip = "10.1.0.4";
    # Wifi
    mac = "c4:ac:59:a6:63:33";
    services.canon-printer = {
      # port not configured through nix
      port = 443;
      selfSigned = true;
      category = "Printers";
      displayName = "Canon";
      description = "Canon Printer Management UI";
    };
  };
  hp-printer = {
    ip = "10.1.0.5";
    # Wifi
    mac = "7c:4d:8f:91:d3:9f";
    services.hp-printer = {
      # port not configured through nix
      port = 443;
      selfSigned = true;
      category = "Printers";
      displayName = "HP";
      description = "HP Printer Management UI";
    };
  };
  protectli = {
    ip = "10.1.0.6";
    # Ethernet
    mac = "00:e0:67:2c:15:f0";
    # other ethernet ports
    # mac = "00:e0:67:2c:15:f1";
    # mac = "00:e0:67:2c:15:f2";
    # mac = "00:e0:67:2c:15:f3";
  };
  rpi4b8a = {
    ip = "10.1.0.7";
    # Ethernet
    # mac = "e4:5f:01:ad:81:3b";
    # Wifi
    mac = "e4:5f:01:ad:81:3d";
  };
  rpi4b8b = {
    ip = "10.1.0.8";
    # Ethernet
    # mac = "e4:5f:01:ad:a0:da";
    # Wifi
    mac = "e4:5f:01:ad:a0:db";
  };
  rpi4b8c = {
    ip = "10.1.0.9";
    # Ethernet
    # mac = "e4:5f:01:ad:9f:27";
    # Wifi
    mac = "e4:5f:01:ad:9f:28";
  };
  rpi4b4a = {
    ip = "10.1.0.10";
    # Ethernet
    # mac = "dc:a6:32:09:ce:24";
    # Wifi
    mac = "dc:a6:32:09:ce:25";
  };
  MacMini-M1 = {
    ip = "10.1.0.11";
    # Ethernet
    mac = "4c:20:b8:de:e4:01";
    # Wifi
    # mac = "4c:20:b8:df:d1:5b";
    services = {
      ollama = {
        port = 11434;
        category = "MacMini";
        displayName = "Ollama";
        description = "Ollama API";
        icon = "sh-ollama";
      };
      odysseus = {
        port = 7070;
        subdomain = "ody";
        category = "MacMini";
        displayName = "Odysseus";
        description = "AI Assistant";
        icon = "sh-odysseus";
      };
    };
  };
  MacMini-Intel = {
    ip = "10.1.0.12";
    # Ethernet
    mac = "68:fe:f7:0e:bc:80";
    # Wifi
    # mac = "f0:18:98:8a:6d:ee";
  };
  macbook-pro = {
    ip = "10.1.0.15";
    # Wifi (Private Wi-Fi Address off; real hardware MAC)
    mac = "f8:4d:89:87:a5:2a";
  };
  fq-m-6kl6hvkq = {
    ip = "10.1.0.16";
    # Wifi (Private Wi-Fi Address off; stable MAC)
    mac = "de:c2:7f:a7:f9:80";
  };
  windows-desktop = {
    ip = "10.1.0.13";
    # Ethernet
    mac = "70:85:c2:8a:53:5b";
    # Wifi
    # mac = "b4:6b:fc:6c:b5:4c";
  };
  steamdeck-nixos = {
    ip = "10.1.0.14";
    mac = "b4:8c:9d:b9:5d:fb";
  };
  oracle-cloud-nixos = {
    ip = "149.130.210.149";
    services.minecraft = {
      port = 7878;
      subdomain = "mc";
      domain = "toyvo.dev";
      category = "Oracle";
      displayName = "Minecraft";
      description = "Minecraft Server";
      icon = "sh-minecraft";
    };
  };
  # cloudflare pages hosted deployments
  cloudflare.services = {
    schedule1 = {
      domain = "toyvo.dev";
      category = "Cloudflare";
      displayName = "Schedule I Calculator";
      description = "Schedule I Calculator";
    };
    LackLuster = {
      subdomain = "lackluster";
      domain = "toyvo.dev";
      category = "Cloudflare";
      displayName = "Lack Luster";
      description = "University Game Project";
    };
    minecraft_modpack = {
      subdomain = "packwiz";
      domain = "toyvo.dev";
      category = "Cloudflare";
      displayName = "Minecraft Modpack";
      description = "Minecraft Packwiz Modpack Definition";
    };
    pdf_margins = {
      subdomain = "pdf";
      domain = "toyvo.dev";
      category = "Cloudflare";
      displayName = "PDF Margins";
      description = "Center PDFs within a physical page for printing";
    };
    "ToyVo.github.io" = {
      subdomain = "collin";
      domain = "diekvoss.com";
      displayName = "Portfolio";
      description = "Portfolio Website";
      category = "Cloudflare";
    };
  };
  publicKeys = {
    "git_toyvo_sign_mldsa44_ed25519.pub" = builtins.readFile ./keys/git_toyvo_sign_mldsa44_ed25519.pub;
    "github_toyvo_auth_mldsa44_ed25519.pub" =
      builtins.readFile ./keys/github_toyvo_auth_mldsa44_ed25519.pub;
    "ssh_toyvo_auth_mldsa44_ed25519.pub" = builtins.readFile ./keys/ssh_toyvo_auth_mldsa44_ed25519.pub;
    "git_toyvo_sign_rsa4096.pub" = builtins.readFile ./keys/git_toyvo_sign_rsa4096.pub;
    "github_toyvo_auth_rsa4096.pub" = builtins.readFile ./keys/github_toyvo_auth_rsa4096.pub;
    "herdr_mobile_pixel10a_ed25519.pub" =
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILbApZSu6caJno0csqUoyDbVPLssy5xSYug94LZ3JIGW herdr-mobile";
  };
}
