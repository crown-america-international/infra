{base, ...}: {
  base.virtualisation = {
    incus = {
      includes = [
        base.virtualisation
        base.virtualisation.incus.user
        base.virtualisation.incus.container-gen
      ];

      user.nixos = {user, ...}: {
        users.users.${user.name}.extraGroups = ["incus-admin"];
      };

      container-gen.nixos = {
        config,
        pkgs,
        ...
      }: {
        environment.systemPackages = [
          (pkgs.writeShellApplication {
            name = "lxc-gen";
            runtimeInputs = [config.virtualisation.incus.package];
            text = ''
              usage() {
                cat <<EOF
              Usage: lxc-gen [-f FLAKE] [-a ALIAS] [-l [-n NAME]] CONFIG

              Build nixosConfigurations.CONFIG from a flake as an Incus container image
              and import it into Incus.

                -f FLAKE   flake reference (default: current directory, or \$LXC_GEN_FLAKE)
                -a ALIAS   image alias (default: nixos/custom/CONFIG)
                -l         also launch an instance after importing
                -n NAME    instance name when launching (default: CONFIG)
              EOF
                exit "''${1:-1}"
              }

              flake="''${LXC_GEN_FLAKE:-.}"
              image_alias=""
              launch=0
              instance=""

              while getopts "f:a:ln:h" opt; do
                case "$opt" in
                  f) flake="$OPTARG" ;;
                  a) image_alias="$OPTARG" ;;
                  l) launch=1 ;;
                  n) instance="$OPTARG" ;;
                  h) usage 0 ;;
                  *) usage 1 ;;
                esac
              done
              shift $((OPTIND - 1))

              [ $# -eq 1 ] || usage 1
              config="$1"
              image_alias="''${image_alias:-nixos/custom/$config}"
              instance="''${instance:-$config}"

              attr="$flake#nixosConfigurations.$config.config.system.build"

              echo ">> Building rootfs (squashfs)..."
              rootfs_dir="$(nix build "$attr.squashfs" --no-link --print-out-paths)"
              rootfs="$(echo "$rootfs_dir"/nixos-lxc-image-*.squashfs)"

              echo ">> Building metadata..."
              metadata_dir="$(nix build "$attr.metadata" --no-link --print-out-paths)"
              metadata="$(echo "$metadata_dir"/tarball/*.tar.xz)"

              echo ">> Importing as $image_alias..."
              incus image import --reuse --alias "$image_alias" "$metadata" "$rootfs"

              if [ "$launch" -eq 1 ]; then
                echo ">> Launching $instance..."
                incus launch "$image_alias" "$instance" -c security.nesting=true
              fi
            '';
          })
        ];
      };

      nixos = {host, ...}: {
        networking.firewall.trustedInterfaces = ["incusbr0"];
        virtualisation.incus = {
          enable = true;

          preseed = {
            # certificates = [];
            # cluster_groups = [];
            # projects = [];
            # networks = [];

            config."core.https_address" = "${host.net.v4.addr}:8443";

            # cluster = {
            #   enabled = true;
            #   server_name = "";
            #   member_config = [];
            #   cluster_address = "";
            #   cluster_certificate = "";
            #   server_address = "";
            #   cluster_token = "";
            #   cluster_certificate_path = "";
            # };

            profiles = [
              {
                name = "default";
                project = "default";

                devices = {
                  ${host.net.interface} = {
                    name = host.net.interface;
                    type = "nic";
                    nictype = "bridged";
                    parent = "br0";
                  };

                  root = {
                    path = "/";
                    pool = "local";
                    type = "disk";
                  };
                };
              }
            ];

            storage_pools = [
              {
                config = {
                  source = "${host.zfs.pool}/virt/incus";
                };
                driver = "zfs";
                name = "local";
              }
            ];
          };
        };

        preservation.preserveAt."/persist".directories = ["/var/lib/incus"];

        disko.devices = {
          zpool.${host.zfs.pool}.datasets = {
            "virt/incus" = {
              type = "zfs_fs";
              options.mountpoint = "legacy";
            };
          };
        };
      };
    };

    docker = {
      includes = [
        base.virtualisation
        base.virtualisation.docker.user
      ];

      user.nixos = {user, ...}: {
        users.users.${user.name}.extraGroups = ["docker"];
      };

      nixos = {host, ...}: {
        virtualisation.docker.enable = true;

        preservation.preserveAt."/persist".directories = [
          "/var/lib/docker"
          "/opt/containerd"
        ];

        disko.devices = {
          zpool.${host.zfs.pool}.datasets = {
            "virt/docker" = {
              type = "zfs_fs";
              mountpoint = "/virt/docker";
              options.mountpoint = "/virt/docker";
            };
          };
        };
      };
    };

    libvirt = {
      includes = [
        base.virtualisation
        base.virtualisation.libvirt.user
      ];

      user.nixos = {user, ...}: {
        users.users.${user.name}.extraGroups = ["libvirtd"];
      };

      nixos = {
        pkgs,
        host,
        ...
      }: {
        networking.firewall.trustedInterfaces = ["virbr0"];
        programs.virt-manager.enable = true;

        preservation.preserveAt."/persist".directories = ["/var/lib/libvirt"];

        disko.devices = {
          zpool.${host.zfs.pool}.datasets = {
            "virt/libvirt" = {
              type = "zfs_fs";
              mountpoint = "/virt/libvirt";
              options.mountpoint = "/virt/libvirt";
            };
          };
        };

        virtualisation.libvirtd = {
          enable = true;

          qemu = {
            package = pkgs.qemu_kvm;
            runAsRoot = true;
            swtpm.enable = true;
            vhostUserPackages = [pkgs.virtiofsd];
          };
        };
      };
    };

    nixos = {host, ...}: {
      disko.devices = {
        zpool.${host.zfs.pool}.datasets = {
          "virt" = {
            type = "zfs_fs";

            options = {
              canmount = "off";
              mountpoint = "none";
            };
          };
        };
      };
    };
  };
}
