{
  den,
  lib,
  ...
}: let
  mkHostId = name: builtins.substring 0 8 (builtins.hashString "sha256" name);
in {
  den = {
    default = {
      nixos = {host, ...}: {
        system.stateVersion = "26.05";
        services.resolved.enable = true;
        time.timeZone = "US/Central";

        networking = {
          useHostResolvConf = lib.mkForce false;

          hostId =
            if host.net.id != "null"
            then host.net.id
            else mkHostId host.name;
        };
      };
    };

    # Remove after 2027-01-01, as it will be the default then
    # See den issues #694/#759
    migrations.user-host-content.acknowledged = true;

    schema.host = {
      includes = [
        den.batteries.user-aspects
        den.batteries.mutual-provider
      ];

      options = {
        git = {
          repo = lib.mkOption {
            type = lib.types.str;
            default = "https://github.com/crown-america-international/infra";
          };

          branch = {
            update = lib.mkOption {
              type = lib.types.str;
              default = "main";
              description = "Branch to use for automated updates";
            };

            build = lib.mkOption {
              type = lib.types.str;
              default = "testing";
              description = "Branch to use for build and push to cachix";
            };
          };
        };

        backup = {
          dataset = lib.mkOption {
            type = lib.types.str;
            default = "";
          };
        };

        build = {
          cache = lib.mkOption {
            type = lib.types.str;
            default = "deagled-smeagol";
            description = "Cachix cache name.";
          };

          exclude = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [];
            description = "Host names to skip automated building";
          };

          interval = lib.mkOption {
            type = lib.types.str;
            default = "5min";
            description = "How often to poll the repo.";
          };
        };

        proc = {
          cores = lib.mkOption {
            default = 1;
            type = lib.types.int;
          };

          threads = lib.mkOption {
            default = 1;
            type = lib.types.int;
          };
        };

        server = {
          domain = lib.mkOption {
            default = "crown-america.com";
            type = lib.types.str;
          };

          subdomain = lib.mkOption {
            type = lib.types.str;
          };

          proxy-port = lib.mkOption {
            type = lib.types.int;
          };
        };

        net = {
          tailnet = lib.mkOption {
            type = lib.types.str;
            default = "taila6bb11.ts.net";
          };

          interface = lib.mkOption {
            type = lib.types.str;
            default = "eth0";
          };

          id = lib.mkOption {
            # type = lib.types.strMatching "[0-9a-f]{8}";
            type = lib.types.str;
            default = "null";
            description = "Stable 8-char hex ID, derived from the host name";
          };

          v4 = {
            addr = lib.mkOption {
              type = lib.types.str;
              default = "null";
            };

            prefix = lib.mkOption {
              default = 24;
              type = lib.types.int;
            };

            dns = {
              primary = lib.mkOption {
                default = "1.1.1.1";
                type = lib.types.str;
              };

              secondary = lib.mkOption {
                default = "1.0.0.1";
                type = lib.types.str;
              };
            };

            gateway = lib.mkOption {
              type = lib.types.str;
              default = "null";
            };
          };

          v6 = {
            addr = lib.mkOption {
              type = lib.types.str;
              default = "null";
            };

            prefix = lib.mkOption {
              default = 64;
              type = lib.types.ints.between [
                0
                128
              ];
            };
          };
        };

        graphics.driver = lib.mkOption {
          default = "null";
          type = lib.types.enum [
            "null" # Empty place holder, mostly for WSL
            "i915" # LIBVA_DRIVER_NAME=i965 (older but works better for Firefox/Chromium)
            "iHD" # LIBVA_DRIVER_NAME=iHD (for HD Graphics starting Broadwell (2014) and newer)

            "RADV" # Default AMDGPU drivers
            "AMDVLK" # Alternate AMDGPU drivers
          ];
        };

        nfs.domain = lib.mkOption {
          default = "local.crown-america.com";
          type = lib.types.str;
        };

        tailscale = {
          tag = lib.mkOption {
            default = "null";
            type = lib.types.enum [
              "nixos-client"
              "nixos-server"
            ];
          };

          ephemeral = lib.mkOption {
            default = false;
            type = lib.types.bool;
          };
        };

        zfs = {
          disks = lib.mkOption {
            type = lib.types.attrsOf lib.types.str;
            default = {};
            description = "Array of disks for ZFS Pool";
          };

          mode = lib.mkOption {
            type = lib.types.enum [
              ""
              "mirror"
              "raidz"
              "raidz1"
              "raidz2"
              "raidz3"
            ];
            default = "";
            description = ''
              zpool layout. "" is a single disk or a stripe, "raidz" is an alias for "raidz1".
            '';
          };

          pool = lib.mkOption {
            type = lib.types.str;
            default = "zroot";
          };
        };

        physical-sink = lib.mkOption {
          type = lib.types.str;
          default = "alsa_output.usb-Focusrite_Scarlett_4i4_USB_D8RFNRC1B8E2E2-00.pro-output-0";
          description = "Physical audio sink";
        };

        physical-source = lib.mkOption {
          type = lib.types.str;
          default = "alsa_input.usb-Focusrite_Scarlett_4i4_USB_D8RFNRC1B8E2E2-00.pro-input-0";
          description = "Physical audio source";
        };

        samba = {
          domain = lib.mkOption {
            type = lib.types.str;
            default = "LOCAL";
          };

          realm = lib.mkOption {
            type = lib.types.str;
            default = "LOCAL.CROWN-AMERICA.COM";
          };
        };

        yubikey.u2f = {
          # YubiKey 5 NFC
          primary = lib.mkOption {
            type = lib.types.str;
            default = "";
          };

          # YubiKey 5C NFC
          secondary = lib.mkOption {
            type = lib.types.str;
            default = "";
          };
        };
      };
    };
  };
}
