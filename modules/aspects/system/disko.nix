{
  inputs,
  base,
  disks,
  ...
}: {
  disks = {
    scratch.nixos = {
      disko.devices.disk.scratch = {
        type = "disk";

        content = {
          type = "gpt";

          partitions.root = {
            size = "100%";

            content = {
              type = "filesystem";
              format = "ext4";
              mountpoint = "/mnt/scratch";
            };
          };
        };
      };
    };

    swap.nixos = {
      host,
      lib,
      ...
    }: let
      swapDisk = builtins.head (builtins.attrNames host.zfs.disks);
    in {
      boot.zswap.enable = true;

      disko.devices = {
        disk =
          lib.mapAttrs (name: device: {
            inherit device;
            content.partitions =
              {}
              // lib.optionalAttrs (name == swapDisk) {
                zswap = {
                  size = "16G";
                  content = {
                    type = "swap";
                    discardPolicy = "both";
                    randomEncryption = true;
                  };
                };
              };
          })
          host.zfs.disks;
      };
    };

    # assemble disk definitions from zfs.disks in schema
    # this should be defined per host BEFORE install
    zfs = {
      disks = {
        includes = [
          disks.zfs.pool
          base.zfs
        ];

        nixos = {
          host,
          lib,
          ...
        }: let
          bootDisk = builtins.head (builtins.attrNames host.zfs.disks);
        in {
          disko.devices = {
            zpool.${host.zfs.pool}.mode = host.zfs.mode;

            disk =
              lib.mapAttrs (name: device: {
                type = "disk";
                inherit device;
                content = {
                  type = "gpt";
                  partitions =
                    {
                      zfs = {
                        size = "100%";
                        content = {
                          type = "zfs";
                          pool = host.zfs.pool;
                        };
                      };
                    }
                    // lib.optionalAttrs (name == bootDisk) {
                      ESP = {
                        size = "1G";
                        type = "EF00";
                        content = {
                          type = "filesystem";
                          format = "vfat";
                          mountpoint = "/boot";
                          mountOptions = ["nofail"];
                        };
                      };
                    };
                };
              })
              host.zfs.disks;
          };
        };
      };

      swap.nixos = {host, ...}: {
        boot.zswap.enable = true;

        disko.devices = {
          zpool.${host.zfs.pool}.datasets = {
            "nixos/zswap" = {
              type = "zfs_volume";
              size = "16G";
              content.type = "swap";

              options = {
                volblocksize = "4096";
                compression = "zle";
                logbias = "throughput";
                sync = "always";
                primarycache = "metadata";
                secondarycache = "none";
                "com.sun:auto-snapshot" = "false";
              };
            };
          };
        };
      };

      pool = {
        encryption.nixos = {host, ...}: {
          disko.devices = {
            zpool.${host.zfs.pool}.datasets."nixos".options = {
              encryption = "aes-256-gcm";
              keyformat = "passphrase";
              #keylocation = "file:///tmp/secret.key";
              keylocation = "prompt";
            };
          };
        };

        nixos = {host, ...}: {
          imports = [inputs.disko.nixosModules.disko];

          fileSystems = {
            "/nix".neededForBoot = true;
            "/persist".neededForBoot = true;
            "/etc/nixos".neededForBoot = true;
          };

          services.sanoid = {
            datasets = {
              "${host.zfs.pool}/nixos/persistence".useTemplate = ["default"];
              "${host.zfs.pool}/nixos/config".useTemplate = ["default"];
            };
          };

          disko.devices = {
            nodev = {
              "/" = {
                fsType = "tmpfs";

                mountOptions = [
                  "size=25%"
                  "mode=755"
                ];
              };
            };

            zpool.${host.zfs.pool} = {
              type = "zpool";
              options.ashift = "12";

              rootFsOptions = {
                mountpoint = "none";
                compression = "zstd";
                acltype = "posixacl";
                xattr = "sa";
                "com.sun:auto-snapshot" = "true";
              };

              datasets = {
                "nixos" = {
                  type = "zfs_fs";
                };

                "nixos/nix" = {
                  type = "zfs_fs";
                  mountpoint = "/nix";

                  options = {
                    mountpoint = "/nix";
                    "com.sun:auto-snapshot" = "false";
                  };
                };

                "nixos/persistence" = {
                  type = "zfs_fs";
                  mountpoint = "/persist";
                  options.mountpoint = "/persist";
                };

                "nixos/config" = {
                  type = "zfs_fs";
                  mountpoint = "/etc/nixos";
                  options.mountpoint = "/etc/nixos";
                };
              };
            };
          };
        };
      };
    };
  };
}
