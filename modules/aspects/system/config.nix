{
  inputs,
  client,
  den,
  base,
  ...
}: {
  base.config = {
    includes = with base.config; [
      console
      kernel
      nix
      sudo
      preservation
      update

      base.sops
      base.shell
      base.tools

      base.networking.firewall
      base.networking.tailscale

      client.monitoring

      den.batteries.hostname
    ];

    console.nixos = {
      i18n.defaultLocale = "en_US.UTF-8";

      console = {
        font = "Lat2-Terminus16";
        useXkbConfig = true;
      };
    };

    kernel.nixos = {
      pkgs,
      lib,
      ...
    }: {
      boot = {
        kernelPackages = lib.mkDefault pkgs.linuxPackages_latest;

        initrd.availableKernelModules = [
          "ahci"
          "nvme"
          "sd_mod"
          "sr_mod"
          "usbhid"
          "usb_storage"
          "xhci_pci"
        ];
      };
    };

    nix.nixos = {host, ...}: {
      nix.settings = {
        sandbox = true;
        max-jobs = host.proc.threads;
        cores = host.proc.cores;
        auto-optimise-store = true;

        experimental-features = [
          "nix-command"
          "flakes"
        ];
      };
    };

    sudo.nixos = {
      security.sudo.keepTerminfo = true;

      security.sudo.extraConfig = ''
        Defaults passwd_timeout=10
        Defaults timestamp_type=global
        Defaults pwfeedback
        Defaults insults
      '';
    };

    preservation.nixos = {
      lib,
      pkgs,
      ...
    }: {
      imports = [inputs.preservation.nixosModules.default];

      system.activationScripts.machineId = {
        text = ''
          if [ -f /persist/etc/ssh/ssh_host_ed25519_key ]; then
            ${pkgs.openssh}/bin/ssh-keygen -f /persist/etc/ssh/ssh_host_ed25519_key -y | sha256sum | cut -c1-32 > /etc/machine-id
          fi
        '';
      };

      preservation = {
        enable = lib.mkDefault true;

        preserveAt."/persist" = {
          directories = [
            "/var/db/sudo/lectured"
            "/var/log"
            "/var/lib/systemd"
            {
              directory = "/var/lib/nixos";
              inInitrd = true;
            }
          ];

          files = [
            {
              file = "/var/lib/systemd/random-seed";
              how = "symlink";
              inInitrd = true;
              configureParent = true;
            }
            {
              file = "/etc/ssh/ssh_host_rsa_key";
              how = "symlink";
              configureParent = true;
            }
            {
              file = "/etc/ssh/ssh_host_ed25519_key";
              how = "symlink";
              configureParent = true;
            }
            {
              file = "/etc/ssh/ssh_host_mldsa44_ed25519_key";
              how = "symlink";
              configureParent = true;
            }
          ];
        };
      };
    };

    watchdog.nixos.boot = {
      kernelParams = ["nowatchdog"];
      blacklistedKernelModules = [
        "iTCO_wdt"
        "iTCO_vendor_support"
        "wdat_wdt"
        "sp5100_tco"
        "softdog"
        "i6300esb"
        "ie6xx_wdt"
        "w83627hf_wdt"
        "it87_wdt"
        "nv_tco"
        "hpwdt"
        "intel_oc_wdt"
      ];
    };

    server = {
      includes = [base.config.server.reboot.if-needed];

      reboot = {
        if-needed.nixos = {pkgs, ...}: {
          systemd.services.reboot-if-needed = {
            description = "Reboot if the running kernel/initrd differ from the current system";
            serviceConfig.Type = "oneshot";
            path = [
              pkgs.coreutils
              pkgs.systemd
            ];
            script = ''
              for f in initrd kernel kernel-modules; do
                if [ "$(readlink /run/booted-system/$f)" != "$(readlink /run/current-system/$f)" ]; then
                  echo "$f changed, rebooting"
                  exec systemctl reboot
                fi
              done
              echo "No reboot needed"
            '';
          };

          systemd.timers.reboot-if-needed = {
            wantedBy = ["timers.target"];
            timerConfig = {
              OnCalendar = "*-*-* 04:00:00";
              RandomizedDelaySec = "30min"; # stagger hosts
              Persistent = false; # don't fire immediately after a missed run
            };
          };
        };

        nixos = {
          pkgs,
          lib,
          ...
        }: {
          # Define the service that triggers the reboot
          systemd.services.periodic-reboot = {
            description = "Scheduled Reboot";
            serviceConfig = {
              Type = "oneshot";
              ExecStart = "${pkgs.systemd}/bin/systemctl reboot";
            };
          };

          # Define the timer that schedules the service
          systemd.timers.periodic-reboot = {
            description = "Trigger a reboot every day";
            wantedBy = ["timers.target"];
            timerConfig = {
              OnCalendar = lib.mkDefault "*-*-* 03:00:00"; # Format: DayOfWeek Year-Month-Day Hour:Minute:Second
              Persistent = true;
            };
          };
        };
      };

      nixos = {
        lib,
        pkgs,
        ...
      }: let
        sshKeysFile = builtins.fetchurl {
          url = "https://github.com/DeagledSmeagol.keys";
          sha256 = "1ckwchzhm5bvzx0h5xkmkyfzd0hn11kb683ln9ccqzzi457rknaz";
        };
      in {
        # Allow root logins
        services.openssh = {
          enable = true;
          settings.PermitRootLogin = "prohibit-password";
          settings.PasswordAuthentication = lib.mkDefault false;
        };

        #Use LTS kernel on servers
        boot.kernelPackages = lib.mkForce pkgs.linuxPackages;

        users = {
          mutableUsers = false;

          users.root = {
            hashedPassword = lib.mkDefault "*";
            openssh.authorizedKeys.keys = map (
              k: ''from="100.64.0.0/10,fd7a:115c:a1e0::/48",restrict,pty ${k}''
            ) [sshKeysFile];
          };
        };
      };
    };
  };
}
