{ inputs, ... }:
{
  flake.modules.nixos."disko/hastur" =
    { lib, ... }:
    {
      imports = [
        inputs.disko.nixosModules.disko
      ];
      fileSystems."/persist".neededForBoot = true;
      systemd.services."mkswap-dev-disk-byx2dpartlabel-diskx2dnvmex2dencryptedSwap".script =
        lib.mkForce ''
          cryptsetup plainOpen -c aes-xts-plain64 -d /dev/urandom \
            --allow-discards \
            --sector-size=4096 \
            --perf-no_read_workqueue \
            --perf-no_write_workqueue \
            --perf-same_cpu_crypt \
            --perf-submit_from_crypt_cpus \
            /dev/disk/by-partlabel/disk-nvme-encryptedSwap dev-disk-byx2dpartlabel-diskx2dnvmex2dencryptedSwap
          mkswap /dev/mapper/dev-disk-byx2dpartlabel-diskx2dnvmex2dencryptedSwap
          udevadm trigger /dev/mapper/dev-disk-byx2dpartlabel-diskx2dnvmex2dencryptedSwap
        '';
      disko.devices = {
        disk = {
          nvme = {
            type = "disk";
            device = "/dev/disk/by-id/nvme-HP_SSD_FX900_Plus_2TB_HBSE53360805325";
            content = {
              type = "gpt";
              partitions = {
                ESP = {
                  size = "2G";
                  type = "EF00";
                  content = {
                    type = "filesystem";
                    format = "vfat";
                    mountpoint = "/efi";
                  };
                };

                cryptroot = {
                  label = "CRYPTROOT";
                  end = "-32G";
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
                        # "persist/tmp" = {
                        #   mountpoint = "/tmp";
                        #   mountOptions = [
                        #     "relatime"
                        #     "nodev"
                        #     "nosuid"
                        #     "discard=async"
                        #     "space_cache=v2"
                        #   ];
                        # };
                      };
                    };
                  };
                };
                encryptedSwap = {
                  end = "100%";
                  content = {
                    type = "swap";
                    randomEncryption = true;
                    discardPolicy = "once";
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

    };
}
