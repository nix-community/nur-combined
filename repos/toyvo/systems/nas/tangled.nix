# Tangled knot + spindle (CI) on the nas: git storage, microVM pipeline
# engine, secretspec env wiring, and the private-address HTTP workarounds.
# Extracted from configuration.nix.
{
  config,
  inputs,
  lib,
  pkgs,
  system,
  ...
}:
let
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
  services.tangled = {
    # Tangled knot (git storage for did:plc:fc23twplb6c5tpvq72eokesv):
    # owns SSH port 22 now — nas sshd moved to 2222 (services.openssh.ports).
    knot-rs = {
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
    spindle = {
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
        "cache.toyvo.dev:6SR8Ud9HdCiSHgpHSMYP87SQHaT8VkvhNXqS9kj9LqU="
      ];
    };
  };
  # Tangled spindle state on the POOL (service runs as root) + microVM image
  # symlink per upstream docs (module imageDir default is /var/lib/spindle/images).
  systemd.tmpfiles.rules = [
    "d /mnt/POOL/tangled/spindle 0750 root root -"
    "L+ /var/lib/spindle/images/nixos - - - - ${spindleImageBig}"
  ];
}
