{
  base,
  inputs,
  ...
}: {
  base.config.gandicloud = {
    includes = [
      base.config
      base.config.server
    ];

    nixos = {lib, ...}: {
      imports = ["${inputs.nixpkgs}/nixos/modules/virtualisation/openstack-config.nix"];
      networking.tempAddresses = "disabled";

      boot = {
        consoleLogLevel = 7;
        kernel.sysctl."kernel.printk" = "4 4 1 7";
        kernelParams = ["console=ttyS0"];

        loader.grub = {
          splashImage = lib.mkForce null;
          device = lib.mkForce "/dev/xvda";
        };

        initrd.kernelModules = [
          "xen-blkfront"
          "xen-tpmfront"
          "xen-kbdfront"
          "xen-fbfront"
          "xen-netfront"
          "xen-pcifront"
          "xen-scsifront"
        ];
      };

      # For "openstack console log show"
      systemd.services = {
        "getty@tty1" = {
          enable = lib.mkForce true;
          wantedBy = ["multi-user.target"];
          serviceConfig.Restart = "always";
        };

        "serial-getty@ttyS0" = {
          enable = true;
          wantedBy = ["multi-user.target"];
          serviceConfig.Restart = "always";
        };
      };

      swapDevices = [
        {
          device = "/swap";
          size = 4096;
        }
      ];
    };
  };
}
