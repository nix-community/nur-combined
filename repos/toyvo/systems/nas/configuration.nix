{
  config,
  ekaPkgs,
  homelab,
  inputs,
  lib,
  pkgs,
  stablePkgs,
  system,
  unstablePkgs,
  ...
}:
let
  inherit (config.networking) hostName;
  # Bigger microVM image: upstream spec is 4GiB/2vCPU/24GiB persist,
  # which OOMs/disk-fills on nixcfg host builds (Framework alone
  # allocates >24GiB). Same image contents; only spec.json numbers
  # change (persist.img is created per-run at the spec size).
  spindleImageBig = pkgs.runCommand "spindle-nixos-image-big" { } ''
    mkdir -p $out
    ln -s ${inputs.tangled.packages.${system}.spindle-nixos-image}/kernel $out/kernel
    ln -s ${inputs.tangled.packages.${system}.spindle-nixos-image}/initrd $out/initrd
    ln -s ${inputs.tangled.packages.${system}.spindle-nixos-image}/store-disk $out/store-disk
    ${pkgs.jq}/bin/jq '.memoryMiB = 16384 | .vcpus = 4 | .volumes[0].sizeMiB = 102400' \
      ${inputs.tangled.packages.${system}.spindle-nixos-image}/spec.json > $out/spec.json
  '';
in
{
  imports = [
    ../../modules/os/nix.nix
    ../../modules/os/security.nix
    ../../modules/os/home-manager.nix
    ../../modules/os/podman.nix
    ../../modules/os/users/toyvo.nix
    ../../modules/os/users/chloe.nix
    ../../modules/os/users/root.nix
    ../../modules/os/users/agent.nix
    ../../modules/nixos/ids.nix
    ../../modules/nixos/boot.nix
    ../../modules/nixos/networking.nix
    ../../modules/nixos/system.nix
    ../../modules/nixos/nix-ld.nix
    ../../modules/nixos/podman.nix
    ../../modules/nixos/k3s.nix
    ../../modules/nixos/netbird.nix
    ../../modules/nixos/k3s-edge.nix
    ../../modules/nixos/k3s-homepage.nix
    ../../modules/nixos/k3s-homeassistant.nix
    ../../modules/nixos/k3s-immich.nix
    ../../modules/nixos/k3s-jellyfin.nix
    ../../modules/nixos/k3s-nextcloud.nix
    ../../modules/nixos/k3s-office.nix
    ../../modules/nixos/k3s-authentik.nix
    ../../modules/nixos/k3s-monitoring.nix
    ../../modules/nixos/k3s-storage.nix
    ../../modules/nixos/k3s-starr.nix
    ../../modules/nixos/monitoring
    ../../modules/nixos/services/ollama.nix
    ../../modules/nixos/services/protonmail-bridge.nix
    ../../modules/nixos/services/repo-maintainer.nix
    ../../modules/nixos/services/signal-cli.nix
    ../../modules/nixos/syncthing.nix
    ../../modules/nixos/tmpfiles.nix
    ./samba.nix
    ./k8s-sync.nix
    inputs.hermes-agent.nixosModules.default
    inputs.catppuccin.nixosModules.catppuccin
    inputs.disko.nixosModules.disko
    inputs.home-manager.nixosModules.default
    inputs.nix-index-database.nixosModules.nix-index
    inputs.nixos-unstable.nixosModules.notDetected
    inputs.nur.modules.nixos.default
    inputs.secretspec.nixosModules.default
    inputs.tangled.nixosModules.knot-rs
    inputs.tangled.nixosModules.spindle
  ];
  home-manager = {
    extraSpecialArgs = {
      inherit
        ekaPkgs
        inputs
        system
        homelab
        stablePkgs
        unstablePkgs
        ;
    };
    sharedModules = [ ./home.nix ];
    users.toyvo.programs.git.settings.safe.directory = "/mnt/POOL/agent/*";
    users.agent.home.homeDirectory = lib.mkForce "/mnt/POOL/agent";
  };

  # Allow root (and libgit2 via nix) to access the flake repo for rebuilds
  environment.etc."gitconfig".text = ''
    [safe]
        directory = /home/toyvo/nixcfg
  '';
  hardware.cpu.amd.updateMicrocode = true;
  networking = {
    hostName = "nas";
    # Resolve the cache domain via the router over LAN. The nas itself is
    # excluded from using it as a substituter (nixcfg.nix.excludeOwnCache),
    # but trusted users and CI can still pick it up from this flake's public
    # nixConfig, and the WAN path back in (hairpin) is broken.
    hosts."${homelab.router.ip}" = [ "cache.toyvo.dev" ];
    firewall = {
      allowedTCPPorts = [
        80
        53
        443
        5432
        8080
        6555 # tangled spindle (spindle.toyvo.dev via Traefik)
        8642 # hermes-agent API
        9119 # hermes-dashboard
        2049 # NFSv4 for k3s shared storage
        4001 # lockd (fixed port, deterministic firewall)
        4002 # mountd (fixed port, deterministic firewall)
        4003 # statd (fixed port, deterministic firewall)
        1025 # protonmail-bridge SMTP relay (LAN-bound for k3s nextcloud; bridge enforces SMTP AUTH)
        5000 # harmonia binary cache (cache.toyvo.dev; Traefik -> nas:5000)
      ];
      allowedUDPPorts = [
        53
        443
        8080
      ];
    };
  };
  boot = {
    plymouth.enable = false; # headless
    loader = {
      systemd-boot.enable = true;
      efi.canTouchEfiVariables = true;
    };
    initrd.availableKernelModules = [
      "nvme"
      "xhci_pci"
      "ahci"
      "usbhid"
      "usb_storage"
      "sd_mod"
    ];
    kernelModules = [ "kvm-amd" ];
    binfmt.emulatedSystems = [ "aarch64-linux" ];
  };
  nixcfg = {
    # NetBird cloud (replaces manual WireGuard).
    netbird.enable = true;
    nix.enable = true;
    k3s = {
      enable = true;
      role = "server";
      traefik.enable = true;
      clusterInit = true;
      tokenFile = config.services.secretspec.secrets.K3S_TOKEN.path;
      # kube-router's iptables-mode netpol controller panics with
      # `cmp sreg undef` when verifying FORWARD rules on this host
      # (nft-owned chain + netbird native-nft rules, iptables 1.8.13/
      # kernel 6.18). No NetworkPolicy resources are used anywhere in
      # the cluster, so disabling the controller costs nothing.
      extraFlags = [ "--disable-network-policy" ];
      extraSANs = [
        "10.1.0.3"
        "nas"
        "nas.diekvoss.net"
        "10.1.0.1"
        "10.1.0.6"
        "10.1.0.12"
      ];
    };
    # First migration passenger; manifests deploy cluster-wide from here.
    k3sHomepage.enable = true;
    # Traefik edge routes generated from homelab.
    k3sEdge.enable = true;
    # Home Assistant (not starr); same cluster-wide pattern.
    k3sHomeassistant.enable = true;
    # Immich (server + ML + Postgres + Valkey, live since 2026-11-14 cutover).
    k3sImmich.enable = true;
    # Jellyfin (official image, UID 359, DRI passthrough); replicas 1 from
    # the start (cold sqlite seed + RO media = no shared-state hazard).
    k3sJellyfin.enable = true;
    # Euro-Office Document Server (all-in-one image, JWT-secured, no
    # forward-auth); greenfield, nothing to retire.
    k3sOffice.enable = true;
    # Nextcloud core (official image, UID 360, bundled Postgres + cron
    # sidecar, Collabora dropped); replicas 1 from the start (fresh empty
    # DB + state pre-flip, edge still routes to the container).
    k3sNextcloud.enable = true;
    # Monitoring stack (Grafana + Prometheus + Loki + Tempo); backends seed
    # from the container's private state at Task 4 (POOL copies are stale).
    k3sMonitoring.enable = true;
    # Authentik SSO in k3s (server + worker/beat + LDAP outpost + redis);
    # file state is empty (everything real lives in host Postgres), so
    # the stack starts fresh-empty. THE FLIP (forwardAuth address) is a
    # separate attended switch — see plan Task 6.
    k3sAuthentik.enable = true;

    # Shared NFS storage (csi-driver-nfs + static pool PVs).
    # Single writer: enable ONLY here, never on another server.
    k3sStorage.enable = true;
    # First starr migration; manifests deploy cluster-wide from here.
    k3sStarr.prowlarr.enable = true;
    # Second starr migration (sonarr); same template + RW media mount.
    k3sStarr.sonarr.enable = true;
    # Third starr migration (lidarr); same template again.
    k3sStarr.lidarr.enable = true;
    # Fourth starr migration (radarr); same template again.
    k3sStarr.radarr.enable = true;
    # Fifth starr migration (readarr); same template again.
    k3sStarr.readarr.enable = true;
    # Sixth starr migration (bazarr); same template, different wiring.
    k3sStarr.bazarr.enable = true;
    # Stateless solver for prowlarr; no storage at all.
    k3sStarr.flaresolverr.enable = true;
    # Last one: VPN-isolated torrent client.
    k3sStarr.qbittorrent.enable = true;
    security.enable = true;
    home-manager.enable = true;
    networking.enable = true;
    system.enable = true;
    boot.enable = true;
    nix-ld.enable = true;
    gui.enable = true;
    dev.enable = true;
    users = {
      agent.enable = true;
      chloe.enable = true;
      root.enable = true;
      toyvo.enable = true;
    };
  };
  users.users.agent.home = lib.mkForce "/mnt/POOL/agent";
  # Remote nix builder for the steamdeck (and any host that holds the
  # matching private key): key-only system user, trusted by the local
  # daemon. Private half is vault item
  # SSH_NIX_REMOTE_BUILDER_AUTH_MLDSA44_ED25519, delivered to the deck
  # by its system-level secretspec; only the public half is in git.
  users = {
    users.nix-remote-builder = {
      isSystemUser = true;
      group = "nix-remote-builder";
      shell = pkgs.bash;
      openssh.authorizedKeys.keys = [
        homelab.publicKeys."ssh_nix_remote_builder_auth_mldsa44_ed25519.pub"
      ];
    };
    groups.nix-remote-builder = { };
  };
  nix.settings.trusted-users = [ "nix-remote-builder" ];
  # The tangled spindle module unconditionally enables virtualisation.docker,
  # which conflicts with podman dockerCompat above. We run spindle's microVM
  # engine (no docker needed); podman's compat socket remains for anything else.
  virtualisation.docker.enable = lib.mkForce false;
  # The spindle verifies knot service-auth tokens by resolving the
  # knot's did:web through idresolver, whose SSRF dialer refuses private
  # addresses unless IDRESOLVER_DEV=1 (SPINDLE_SERVER_DEV doesn't cover
  # it). knot.toyvo.dev resolves to router LAN/ULA addresses from here,
  # so without this every knot notifyEvent got a 503.
  systemd.services.spindle.environment.IDRESOLVER_DEV = "1";
  # nsncd was seen (strace, 2026-12-24) never answering a knot
  # getaddrinfo for spindle.toyvo.dev while an /etc/hosts pin existed.
  # The pin is gone, so this is probably unnecessary; see todos.md.
  services.nscd.config = ''
    enable-cache hosts no
  '';
  services = {
    cockpit = {
      enable = true;
      openFirewall = true;
      port = homelab.${hostName}.services.cockpit.port;
      allowed-origins = [ "https://cockpit.diekvoss.net" ];
      plugins = with pkgs; [
        cockpit-machines
        cockpit-podman
        cockpit-files
      ];
    };
    # Forgejo + forgejo-runner removed 2026-12-24 (Tangled is primary;
    # state remains untouched at /mnt/POOL/forgejo for archive/rollback).
    # Tangled knot (git storage for did:plc:fc23twplb6c5tpvq72eokesv):
    # owns SSH port 22 now — nas sshd moved to 2222 (services.openssh.ports).
    tangled.knot-rs = {
      enable = true;
      stateDir = "/mnt/POOL/tangled/knot";
      environmentFile = config.services.secretspec.templates."knot.env".path;
      settings = {
        server = {
          hostname = "knot.toyvo.dev";
          admins = [ "did:plc:fc23twplb6c5tpvq72eokesv" ];
          # Module default is 127.0.0.1:5555; the Traefik edge dials nas:5555.
          listen_addr = "0.0.0.0:5555";
          # Port 22 so Tangled's portless clone URLs work; sshd moved to 2222.
          ssh_listen_addr = "[::]:22";
        };
        # The knot's outbound HTTP client (DID resolution, spindle
        # notices) uses netguard::GuardedResolver, which drops every
        # resolved address in 10/8, 100.64/10, fc00::/7 etc. and fails the
        # request as a reqwest "connect: error sending request". From the
        # nas, spindle.toyvo.dev only resolves to the router's LAN/ULA
        # addresses (and the public path to oracle is closed to us), so
        # with the guard on knot->spindle could never connect. Same
        # tradeoff as the spindle's `dev = true`; admission is closed.
        http.block_private_addresses = false;
        atproto.plc_directory = "https://plc.directory";
        contact.email = "toyvo@toyvo.dev";
        # Explicit even though it's the module default: one-way door per repo.
        git.object_format = "sha256";
        xrpc = {
          trusted_proxy_header = "x-forwarded-for";
          trusted_proxies = [ "10.1.0.1" ]; # router Traefik edge
        };
      };
    };
    # Tangled spindle (CI): standalone, microVM engine, local-disk artifacts.
    tangled.spindle = {
      enable = true;
      server = {
        hostname = "spindle.toyvo.dev";
        owner = "did:plc:fc23twplb6c5tpvq72eokesv";
        # Dev mode allows private-network addresses: from the nas,
        # knot.toyvo.dev resolves to router ULA/LAN IPs, which the SSRF
        # guard otherwise refuses ("fc00::/7 is blocked" on every repo
        # manifest fetch -> RepoNotFound in the UI). Admission is closed
        # (owner-only), bounding the tradeoff to our own knots/workflows.
        dev = true;
        # Keep the state that matters (db/secrets, checkouts, hydrant) on the POOL;
        # artifact disk.dir stays at the module default /var/log/spindle.
        dbPath = "/mnt/POOL/tangled/spindle/spindle.db";
        repoDir = "/mnt/POOL/tangled/spindle/repos";
        hydrant.dir = "/mnt/POOL/tangled/spindle/hydrant";
      };
      keyPath = config.services.secretspec.secrets.TANGLED_SPINDLE_KEY_PEM.path;
      contact.email = "toyvo@toyvo.dev";
      artifactStores.s3.bucket = ""; # local disk only; module default is Tangled's bucket
      # Default 5m timeout kills real builds (nixcfg hosts/packages take
      # hours). Operator-wide; override per-repo with spindle quotas if needed.
      pipelines.workflowTimeout = "4h";
      pipelines.nixCache.readUrls = [
        "https://cache.nixos.org"
        "https://cache.toyvo.dev"
      ];
      # Guest builds upload back into the host store (the live cache
      # import path), restoring the Forgejo host-runner's store sharing
      # for substitution by later runs + harmonia. Upstream's stated
      # precondition is a trusted-only spindle: admission is closed
      # above (owner + allowlist). sharePrivateBuilds stays false, so
      # private repos' builds are not uploaded to the shared cache.
      pipelines.nixCache.uploadUrl = "local";
      # Guests only trust cache.nixos.org by default, so everything
      # served by our harmonia (and spindle's own imported paths) was
      # ignored as unsigned and rebuilt from source in every VM.
      pipelines.nixCache.trustedPublicKeys = [
        "cache.toyvo.dev:6bv4Qc2/SVaWnWzDOUcoB4pT3i3l4wcM+WrhRBFb7E4="
      ];
    };
    harmonia.cache = {
      enable = true;
      signKeyPaths = [ config.services.secretspec.secrets.CACHE_PRIV_KEY_PEM.path ];
      settings = {
        # Same endpoint Traefik already routes (cache.toyvo.dev -> nas:5000).
        # Replaces nix-serve, which is uninstallable on this nixpkgs: its
        # workers need the Nix::Config perl bindings, and no package in-tree
        # provides them anymore, so every worker dies on startup.
        bind = "[::]:${toString homelab.${hostName}.services.nix-serve.port}";
        # Match the Priority nix-serve advertised, so clients keep preferring
        # the local cache over cache.nixos.org.
        priority = 30;
      };
    };
    ollama = {
      enable = true;
      port = homelab.${hostName}.services.ollama.port;
    };
    openssh = {
      enable = true;
      # 2222: the tangled knot owns port 22 (git-over-SSH) since Forgejo dropped.
      ports = [ 2222 ];
      settings.PasswordAuthentication = false;
    };
    postgresql = {
      enable = true;
      enableTCPIP = true;
      authentication = lib.mkOverride 10 ''
        local all postgres         peer map=postgres
        local all all              peer
        host  all all 127.0.0.1/32 md5
        host  all all ::1/128      md5
        host  dioxus_music  dioxus_music  10.1.0.0/16  scram-sha-256
        host  discord_bot  discord_bot  10.1.0.0/16  scram-sha-256
        host  authentik  authentik  10.200.0.0/16  scram-sha-256
        host  authentik  authentik  10.1.0.0/16  scram-sha-256
        # k3s pods (server/worker) reach Postgres with pod IPs (10.42/16,
        # no SNAT on this path — proven by the 10.42.0.94 pg_hba rejection).
        host  authentik  authentik  10.42.0.0/16  scram-sha-256
      '';
    };
    protonmail-bridge.enable = true;
    samba.enable = true;
    nfs.server = {
      enable = true;
      # Fixed ports so the firewall stays deterministic (v4-only traffic,
      # single port 2049 in practice).
      lockdPort = 4001;
      mountdPort = 4002;
      statdPort = 4003;
      createMountPoints = true;
      exports = ''
        /mnt/POOL/k3s-test 10.1.0.0/24(rw,sync,no_subtree_check,root_squash)
        # RW: sonarr (and future *arrs) import into the library here.
        # Pod-level read-only is still enforced separately via the
        # pool-public-ro PV (mountOptions ro + csi.readOnly).
        /mnt/POOL/Public 10.1.0.0/24(rw,sync,no_subtree_check,root_squash)
        # RW: k8s immich-server mounts the photo library here at /data.
        /mnt/POOL/immich/library 10.1.0.0/24(rw,sync,no_subtree_check,root_squash)
        # RW: k8s nextcloud external-storage mounts (verified local mounts).
        /mnt/POOL/Collin 10.1.0.0/24(rw,sync,no_subtree_check,root_squash)
        /mnt/POOL/Chloe 10.1.0.0/24(rw,sync,no_subtree_check,root_squash)
      '';
    };
    spice-vdagentd.enable = true;
    monitoring.enable = true;
    syncthing = {
      enable = true;
      settings.folders."llm-wiki" = {
        path = "/mnt/POOL/agent/wiki";
        id = "llm-wiki";
        label = "LLM Wiki";
        devices = [ ]; # Add devices manually via web UI after pairing
        versioning = {
          type = "simple";
          params.keep = "5";
        };
      };
    };
  };

  # Set authentik user password from sops secret at activation time
  systemd.services.postgresql.postStart = lib.mkAfter ''
    ${config.services.postgresql.package}/bin/psql -tAc "ALTER ROLE authentik PASSWORD '$(cat ${config.services.secretspec.secrets.AUTHENTIK_DB_PASSWORD.path})';"
  '';

  catppuccin = {
    enable = true;
    autoEnable = true;
  };
  # Relay the bridge's localhost-only SMTP port to the LAN for the k8s
  # Nextcloud pod (pods can't reach a container veth). The veth relay was
  # removed with the retired container; the bridge itself enforces SMTP
  # AUTH, so a LAN-bound relay is not an open relay.
  systemd.services.protonmail-bridge-relay-lan = {
    description = "Relay protonmail-bridge SMTP to LAN for k3s nextcloud";
    after = [
      "network.target"
      "protonmail-bridge.service"
    ];
    wants = [ "protonmail-bridge.service" ];
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      ExecStart = "${pkgs.socat}/bin/socat TCP-LISTEN:1025,bind=10.1.0.3,fork,reuseaddr TCP:127.0.0.1:1025";
      Restart = "on-failure";
      RestartSec = "5s";
      DynamicUser = true;
    };
  };
  users.users.toyvo.extraGroups = [ "libvirtd" ];
  home-manager.users.toyvo.programs.beets.settings.directory = "/mnt/POOL/Public/Music";
  programs.dconf.enable = true;
  environment.systemPackages = with pkgs; [
    # bottles
    virt-manager
    virt-viewer
    spice
    spice-gtk
    spice-protocol
    virtio-win
    guestfs-tools
    libosinfo
    win-spice
    distrobox
    signal-cli
    git
    btop
    tree
    tmux
    pre-commit
    eza
    tldr
    python3
  ];
  virtualisation = {
    libvirtd = {
      enable = true;
      qemu.swtpm.enable = true;
    };
    spiceUSBRedirection.enable = true;
  };
  security.sudo.extraConfig = ''
    %wheel ALL=(ALL) NOPASSWD: /run/current-system/sw/bin/nixos-container *
    %wheel ALL=(ALL) NOPASSWD: /run/current-system/sw/bin/journalctl *
    %wheel ALL=(ALL) NOPASSWD: /run/current-system/sw/bin/systemctl status *
    # TEMPORARY DEBUG: passwordless k3s for faster agent-driven diagnostics.
    %wheel ALL=(ALL) NOPASSWD: /run/current-system/sw/bin/k3s *
    %wheel ALL=(ALL) NOPASSWD: /run/current-system/sw/bin/kubectl *
  '';

  systemd.targets = {
    sleep.enable = false;
    suspend.enable = false;
    hibernate.enable = false;
    hybrid-sleep.enable = false;
  };
  services.signal-cli = {
    enable = true;
    environmentFile = config.services.secretspec.templates."signal-cli.env".path;
  };
  # Disabled 2026-12-24: it polls the Forgejo API, which no longer exists.
  # Rebuild against Tangled (or retire) as follow-up; state left untouched.
  services.repo-maintainer = {
    enable = false;
    stateDir = "/mnt/POOL/repo-maintainer";
    forgejoLogDir = "/mnt/POOL/forgejo/data/actions_log";
    environmentFile = config.services.secretspec.templates."repo-maintainer.env".path;
  };
  services.hermes-agent = {
    enable = true;
    user = "agent";
    group = "agent";
    createUser = false;
    # Built-in dashboard backend (replaces the old custom services.hermes-dashboard
    # module, which passed the now-dead `--insecure` flag). Runs
    # `hermes dashboard --host 0.0.0.0 --port 9119` as hermes-backend.service.
    # A non-loopback bind engages the dashboard auth gate, satisfied below by
    # native OIDC against Authentik (self-hosted provider).
    backend = {
      mode = "dashboard";
      host = "0.0.0.0";
      port = homelab.${hostName}.services.hermes_dashboard.port;
    };
    settings = {
      model = {
        # see https://models.dev/?search=opencode&sort=output-costper&order=asc if considering different models, same api key, but url is different https://opencode.ai/zen/v1 vs https://opencode.ai/zen/go/v1
        default = "muse-ember-1.1";
        provider = "opencode-go";
        base_url = "https://opencode.ai/zen/go/v1";
        api_mode = "chat_completions";
      };
      toolsets = [ "hermes-cli" ];
      display.personality = "kawaii";
      dashboard = {
        # Public URL behind the router Traefik edge. Its hostname is
        # trusted by the Host/Origin guards and it builds the OIDC
        # redirect_uri (https://hermes.diekvoss.net/auth/callback).
        public_url = "https://hermes.diekvoss.net";
        # Trust X-Forwarded-Proto/-Host from the router reverse proxy.
        trusted_proxies = [ homelab.router.ip ];
        oauth.self_hosted = {
          issuer = "https://auth.diekvoss.net/application/o/hermes/";
          # Client ID from the Authentik OAuth2/OIDC provider (slug
          # hermes). Fill in after creating it in the Authentik UI.
          client_id = "2YLxUNkZnHxrwSK2LzpeQ4YUUv1UkIOcODQmAcRQ";
          scopes = "openid profile email";
        };
      };
    };
    stateDir = "/mnt/POOL/agent";
    # agent.env must also export HERMES_DASHBOARD_OIDC_CLIENT_SECRET (the
    # confidential-client secret from the Authentik provider); env wins over
    # config.yaml and keeps the secret out of the world-readable store.
    environmentFiles = [ config.services.secretspec.templates."agent.env".path ];
    environment = {
      API_SERVER_HOST = "0.0.0.0";
      WIKI_PATH = "/mnt/POOL/agent/wiki";
    };
    addToSystemPackages = true;
  };
  # Allow hermes-agent to use sudo for nixos-rebuild (upstream sets NoNewPrivileges=true)
  systemd.services.hermes-agent.serviceConfig.NoNewPrivileges = lib.mkForce false;

  # Expand PATH for hermes services so spawned terminals/shells have access to
  # system packages (nix, nixos-rebuild, git, etc.) and hermes's home-manager profile.
  # The upstream units hardcode PATH to only coreutils/findutils/gnugrep/gnused/systemd.
  # Appending a later Environment=PATH=... directive overrides the earlier one in systemd.
  systemd.services.hermes-agent.serviceConfig.Environment = [
    "PATH=/run/current-system/sw/bin:/nix/var/nix/profiles/default/bin:/etc/profiles/per-user/agent/bin:/mnt/POOL/agent/.nix-profile/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"
  ];

  # nas pilot: provision system secrets from Proton Pass at runtime.
  # sops block below retained as instant rollback during the pilot.
  # Dedicated per-host manifest (only nas keys): the root manifest would
  # put all ~90 declarations into the plan as required secrets. writeText
  # keeps the manifest in the toplevel closure — a plain path literal
  # stringifies to a flake-source store path that is not a dependency of
  # the plan derivation and disappears after GC (Protectli lesson).
  services.secretspec = {
    enable = true;
    manifest = pkgs.writeText "nas-secretspec.toml" (builtins.readFile ./secretspec.toml);
    profile = "default";
    buildFeatures = [
      "cli"
      "kubernetes"
    ];
    extraPackages = [
      pkgs.proton-pass-cli
      pkgs.kubectl
    ];
    useSystemdActivation = true;
    secrets = {
      AUTHENTIK_BOOTSTRAP_PASSWORD.mode = "0444";
      AUTHENTIK_DB_PASSWORD = {
        mode = "0444";
        owner = "postgres";
      };
      AUTHENTIK_LDAP_TOKEN.mode = "0444";
      AUTHENTIK_SECRET_KEY.mode = "0444";
      GRAFANA_ADMIN_PASSWORD.mode = "0444";
      GRAFANA_SECRET_KEY.mode = "0444";
      PROTONMAIL_BRIDGE_SMTP_PASSWORD.mode = "0444";
      TANGLED_KNOT_MASTER_KEY.mode = "0444";
      TANGLED_SPINDLE_KEY_PEM.mode = "0444";
    };
    templates = {
      "agent.env" = {
        owner = "agent";
        units = [ "hermes-agent.service" ];
        content = ''
          API_SERVER_ENABLED=true
          API_SERVER_KEY=your-secret-key
          HASS_TOKEN=${config.services.secretspec.secrets.HOMEASSISTANT_API_KEY.placeholder}
          HASS_URL=https://home-assistant.diekvoss.net
          HERMES_DASHBOARD_OIDC_CLIENT_SECRET=${config.services.secretspec.secrets.HERMES_DASHBOARD_OIDC_CLIENT_SECRET.placeholder}
          HERMES_MAX_ITERATIONS=90
          OPENCODE_GO_API_KEY=${config.services.secretspec.secrets.OPENCODE_API_KEY.placeholder}
          OPENROUTER_API_KEY=${config.services.secretspec.secrets.OPENROUTER_API_KEY.placeholder}
          SIGNAL_ACCOUNT=${config.services.secretspec.secrets.SIGNAL_ACCOUNT.placeholder}
          SIGNAL_ALLOWED_USERS=${config.services.secretspec.secrets.SIGNAL_ALLOWED_USERS.placeholder}
          SIGNAL_HTTP_URL=http://127.0.0.1:8181
        '';
      };
      # No `units` here on purpose: repo-maintainer is a ~90s cyclic
      # oneshot (Restart=always). Listing it would make every cycle
      # Require-pull a full secretspec refresh. It re-reads its env
      # file on every cycle anyway, so it picks up changes unaided.
      "repo-maintainer.env" = {
        content = ''
          FORGEJO_TOKEN=${config.services.secretspec.secrets.FORGEJO_TOYVO_TOKEN.placeholder}
          OPENCODE_GO_API_KEY=${config.services.secretspec.secrets.OPENCODE_API_KEY.placeholder}
        '';
      };
      "knot.env" = {
        owner = "knot";
        units = [ "knot-rs.service" ];
        content = ''
          KNOT_MASTER_KEY=${config.services.secretspec.secrets.TANGLED_KNOT_MASTER_KEY.placeholder}
        '';
      };
      "signal-cli.env" = {
        owner = "signal-cli";
        units = [ "signal-cli.service" ];
        content = ''
          SIGNAL_ACCOUNT=${config.services.secretspec.secrets.SIGNAL_ACCOUNT.placeholder}
        '';
      };
    };
  };
  # pass-cli (protonpass provider) keeps its session as root: filesystem key
  # storage so it survives reboots (kernel keyring does not), in a persisted
  # dir the sandboxed service may write (ProtectHome hides /root). The PAT
  # itself is an imperative per-machine file (see secretspec-login.nix).
  systemd.services.secretspec = {
    serviceConfig = {
      Environment = [
        "PROTON_PASS_KEY_PROVIDER=fs"
        "PROTON_PASS_SESSION_DIR=/var/lib/secretspec/pass-session"
        "HOME=/var/lib/secretspec/home"
      ];
      ReadWritePaths = [
        "/var/lib/secretspec/pass-session"
        "/var/lib/secretspec/home"
      ];
      ExecStartPre = toString (import ./secretspec-login.nix { inherit pkgs; });
    };
  };
  systemd.tmpfiles.rules = [
    "d /var/lib/secretspec/pass-session 0700 root root -"
    "d /var/lib/secretspec/home 0700 root root -"
    # Tangled spindle state on the POOL (service runs as root) + microVM image
    # symlink per upstream docs (module imageDir default is /var/lib/spindle/images).
    "d /mnt/POOL/tangled/spindle 0750 root root -"
    "L+ /var/lib/spindle/images/nixos - - - - ${spindleImageBig}"
  ];
  # Order k3s after the secretspec refresh and restart it on token change.
  services.secretspec.secrets.K3S_TOKEN.units = [ "k3s.service" ];

  # Set ACLs so container users can access external storage directories.
  # systemd-tmpfiles handles default ACLs (for new files); the apply-generated-acls
  # service recursively applies ACLs to existing files at boot.
  systemd.tmpfiles.generateRules = {
    # Mutual home access: agent, toyvo, and chloe can access each other's homes.
    "/home/toyvo" = with config.ids.uids; [
      agent
      toyvo
    ];
    "/home/chloe" = with config.ids.uids; [ chloe ];
    "/mnt/POOL/agent" = with config.ids.uids; [
      agent
      toyvo
    ];

    # Shared data directories.
    "/mnt/POOL/Chloe" = with config.ids.uids; [
      chloe
      nextcloud
    ];
    "/mnt/POOL/Collin" = with config.ids.uids; [
      nextcloud
      toyvo
      agent
    ];
    "/mnt/POOL/Public" = with config.ids.uids; [
      bazarr
      chloe
      deluge
      agent
      lidarr
      nextcloud
      prowlarr
      qbittorrent
      radarr
      readarr
      sonarr
      toyvo
      transmission
    ];

    # All starr users can access each other's subdirectories.
    "/mnt/POOL/starr" = with config.ids.uids; [
      bazarr
      deluge
      agent
      lidarr
      prowlarr
      qbittorrent
      radarr
      readarr
      sonarr
      toyvo
      transmission
    ];

  };
  # The repo checkout: keep file ACLs VCS-clean between boots (new files
  # are born without default ACLs; the 5-minute timer re-asserts entries).
  # Scoped to the checkout only — never list media trees here (see option).
  systemd.tmpfiles.generateRulesContinuous = {
    "/home/toyvo/nixcfg" = with config.ids.uids; [
      agent
      toyvo
    ];
  };
  systemd.tmpfiles.generateRules = {
    # Service-specific directories.
    "/mnt/POOL/home-assistant" = with config.ids.uids; [
      hass
      toyvo
    ];
    "/mnt/POOL/immich" = with config.ids.uids; [
      immich
      toyvo
    ];
    "/mnt/POOL/jellyfin" = with config.ids.uids; [
      jellyfin
      toyvo
    ];
    "/mnt/POOL/nextcloud" = with config.ids.uids; [
      nextcloud
      toyvo
    ];
    "/mnt/POOL/authentik" = with config.ids.uids; [
      authentik
      toyvo
    ];
    "/mnt/POOL/authentik-redis" = with config.ids.uids; [
      authentik
      toyvo
    ];
  };
  zramSwap.enable = true;
  disko.devices = {
    disk.nvme0n1 = {
      type = "disk";
      device = "/dev/nvme0n1";
      content = {
        type = "gpt";
        partitions = {
          ESP = {
            name = "ESP";
            size = "500M";
            type = "EF00";
            content = {
              type = "filesystem";
              format = "vfat";
              mountpoint = "/boot";
              extraArgs = [
                "-n"
                "BOOT"
              ];
            };
          };
          root = {
            size = "100%";
            content = {
              type = "btrfs";
              extraArgs = [
                "-f"
                "-L"
                "NIXOS"
              ];
              subvolumes = {
                "@" = {
                  mountpoint = "/";
                };
                "@home" = {
                  mountOptions = [ "compress=zstd" ];
                  mountpoint = "/home";
                };
                "@var" = {
                  mountOptions = [ "compress=zstd" ];
                  mountpoint = "/var";
                };
                "@nix" = {
                  mountOptions = [
                    "compress=zstd"
                    "noatime"
                  ];
                  mountpoint = "/nix";
                };
              };
            };
          };
        };
      };
    };
    disk.sda = {
      type = "disk";
      device = "/dev/sda";
      content = {
        type = "gpt";
        partitions = {
          pool = {
            size = "100%";
            content = {
              device = "/dev/disk/by-label/POOL";
              type = "btrfs";
              extraArgs = [
                "-d"
                "raid1"
                "-m"
                "raid1"
                "/dev/sda"
                "/dev/sdb"
                "-f"
                "-L"
                "POOL"
              ];
              mountpoint = "/mnt/POOL";
              mountOptions = [
                "compress=zstd"
                "noatime"
              ];
            };
          };
        };
      };
    };
    disk.sdb = {
      type = "disk";
      device = "/dev/sdb";
    };
  };
}
