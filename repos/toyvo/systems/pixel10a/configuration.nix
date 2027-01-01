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
{
  imports = [
    ../../modules/os/security.nix
    ../../modules/nixos/network/netbird.nix
    inputs.home-manager.nixosModules.default
    inputs.nix-index-database.nixosModules.nix-index
    inputs.nixos-avf.nixosModules.avf
    inputs.nixos-unstable.nixosModules.notDetected
    inputs.nur.modules.nixos.default
    inputs.secretspec.nixosModules.default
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
  };
  avf.defaultUser = "toyvo";
  nixcfg.security.enable = true;
  # NetBird cloud (replaces manual WireGuard); home LAN via the router's
  # NetBird network route.
  nixcfg.netbird.enable = true;
  # Provision the NetBird setup key from Proton Pass at runtime
  # (Protectli/nas pattern). NOTE: the Proton Pass PAT is NOT in sops —
  # imperative per-machine file at /var/lib/secretspec/proton-pass-pat
  # (0600 root), like the age key.
  services.secretspec = {
    enable = true;
    manifest = pkgs.writeText "pixel10a-secretspec.toml" (builtins.readFile ./secretspec.toml);
    profile = "default";
    buildFeatures = [ "cli" ];
    extraPackages = [ pkgs.proton-pass-cli ];
    useSystemdActivation = true;
  };
  # The PAT re-login needs working DNS/network to Proton Pass, which a
  # boot/switch may not have yet: order after network-online, retry the
  # login (shared script), and restart on failure so a recovered
  # PAT/DNS self-heals without a manual restart.
  systemd.services.secretspec.after = [ "network-online.target" ];
  systemd.services.secretspec.wants = [ "network-online.target" ];
  systemd.services.secretspec.serviceConfig = {
    Environment = [
      "PROTON_PASS_KEY_PROVIDER=fs"
      "PROTON_PASS_SESSION_DIR=/var/lib/secretspec/pass-session"
      "HOME=/var/lib/secretspec/home"
    ];
    ReadWritePaths = [
      "/var/lib/secretspec/pass-session"
      "/var/lib/secretspec/home"
    ];
    Restart = "on-failure";
    RestartSec = "30s";
    # Lazy PAT renewal (2h sessions): check validity, login only if expired.
    ExecStartPre = toString (import ../../lib/secretspec-protonpass-login.nix { inherit pkgs; });
  };
  systemd.tmpfiles.rules = [
    "d /var/lib/secretspec/pass-session 0700 root root -"
    "d /var/lib/secretspec/home 0700 root root -"
  ];
  networking.hostName = "pixel10a";
  services = {
    openssh = {
      enable = true;
      settings.PasswordAuthentication = false;
    };
    resolved.settings.Resolve.DNSSEC = "false";
  };
  system.stateVersion = "26.11";
}
