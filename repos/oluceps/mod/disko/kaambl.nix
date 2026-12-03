{ inputs, ... }:
{
  flake.modules.nixos."disko/kaambl" = {
    imports = [
      inputs.disko.nixosModules.disko
    ];
    disko.devices = {
      disk = {
        nvme = {
          type = "disk";
          device = "/dev/disk/by-id/nvme-WDS100T3X0C-00SJG0_21191G463913";
          content = {
            type = "gpt";
            partitions = {
              esp = {
                label = "ESP";
                priority = 1;
                start = "2048s";
                end = "4196351s";
                type = "EF00";
                content = {
                  type = "filesystem";
                  format = "vfat";
                  mountpoint = "/efi";
                };
              };
              cryptroot = {
                label = "CRYPTROOT";
                priority = 2;
                start = "4196352s";
                end = "1334030335s";
                content = {
                  type = "luks";
                  name = "cryptroot";
                  settings = {
                    allowDiscards = true;
                    bypassWorkqueues = true;
                    crypttabExtraOpts = [
                      "same-cpu-crypt"
                      "submit-from-crypt-cpus"
                      "fido2-device=auto"
                      "tpm2-device=auto"
                      "tpm2-measure-pcr=yes"
                    ];
                  };
                  content = {
                    type = "btrfs";
                    extraArgs = [
                      "--label nixos"
                      "-f"
                      "--csum xxhash64"
                      "--features"
                      "block-group-tree"
                    ];
                    subvolumes = {
                      "persist" = {
                        mountpoint = "/persist";
                        mountOptions = [
                          "compress-force=zstd:1"
                          "noatime"
                          "discard=async"
                          "space_cache=v2"
                        ];
                      };
                      "nix" = {
                        mountpoint = "/nix";
                        mountOptions = [
                          "compress-force=zstd:1"
                          "noatime"
                          "discard=async"
                          "space_cache=v2"
                          "nodev"
                          "nosuid"
                        ];
                      };
                      "var" = {
                        mountpoint = "/var";
                        mountOptions = [
                          "compress-force=zstd:1"
                          "noatime"
                          "discard=async"
                          "space_cache=v2"
                        ];
                      };
                      "persist/tmp" = {
                        mountpoint = "/tmp";
                        mountOptions = [
                          "relatime"
                          "nodev"
                          "nosuid"
                          "discard=async"
                          "space_cache=v2"
                        ];
                      };
                    };
                  };
                };
              };
              # encryptedSwap = {
              #   size = "16G";
              #   content = {
              #     type = "swap";
              #     randomEncryption = true;
              #   };
              # };
              plainSwap = {
                priority = 3;
                start = "1334030336s";
                end = "1367584767s";
                content = {
                  type = "swap";
                  discardPolicy = "both";
                  resumeDevice = true; # resume from hiberation from this device
                };
              };
            };
          };
        };
      };
      nodev = {
        "/" = {
          fsType = "tmpfs";
          mountOptions = [
            "relatime"
            "nosuid"
            "nodev"
            "size=2G"
            "mode=755"
          ];
        };
      };
    };

    fileSystems."/persist".neededForBoot = true;

  };
}
