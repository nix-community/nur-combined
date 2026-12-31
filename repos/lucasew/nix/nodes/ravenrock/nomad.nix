{ pkgs, lib, ... }:

{
  services.nomad = {
    enable = true;

    settings = {
      # Keep the paths used by the current Ubuntu/HashiCorp Nomad install so
      # an in-place migration preserves server state and job volumes.
      data_dir = lib.mkForce "/var/lib/nomad/data";
      datacenter = "br_hostinger_vps";
      server = {
        enabled = true;
        bootstrap_expect = 1;
      };
      client = {
        enabled = true;
        network_interface = "tailscale0";
        alloc_mounts_dir = lib.mkForce "/var/lib/nomad/alloc_mounts";
        gc_max_allocs = 16;
        servers = [
          "ravenrock"
          "whiterun"
        ];
        server_join = lib.mkForce { };
        host_network = {
          public = {
            interface = "tailscale0";
          };
        };
        host_volume = {
          consul_data = {
            path = "/var/lib/nomad/consul";
            read_only = false;
          };
          postgresql_data = {
            path = "/var/lib/nomad/postgres";
            read_only = false;
          };
          root = {
            path = "/var/lib/nomad/root_volume";
            read_only = false;
            dynamic = true;
          };
        };
      };
      plugin = lib.mkForce [
        {
          nomad-driver-podman = {
            config = { };
          };
        }
        {
          docker = {
            config = {
              volumes = [
                {
                  enabled = true;
                }
              ];
            };
          };
        }
      ];
    };
  };

  systemd.services.nomad.preStart = ''
    ${pkgs.coreutils}/bin/mkdir -p \
      /var/lib/nomad/data \
      /var/lib/nomad/alloc_mounts \
      /var/lib/nomad/consul \
      /var/lib/nomad/postgres \
      /var/lib/nomad/root_volume
  '';
}
