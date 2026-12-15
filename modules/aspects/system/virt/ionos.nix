{
  base,
  inputs,
  ...
}: {
  base.config.ionos = {
    includes = [
      base.config
      base.config.server
    ];

    nixos = {lib, ...}: {
      imports = ["${inputs.nixpkgs}/nixos/modules/profiles/qemu-guest.nix"];

      boot = {
        initrd = {
          kernelModules = ["nvme"];

          availableKernelModules = [
            "ata_piix"
            "uhci_hcd"
            "xen_blkfront"
            "vmw_pvscsi"
          ];
        };

        loader = {
          efi.efiSysMountPoint = "/boot/efi";
          grub = {
            efiSupport = true;
            efiInstallAsRemovable = true;
            device = "nodev";
          };
        };
      };

      fileSystems = {
        "/" = {
          device = "/dev/disk/by-label/cloudimg-rootfs";
          fsType = "ext4";
        };

        "/boot/efi" = {
          device = "/dev/disk/by-label/UEFI";
          fsType = "vfat";
        };
      };

      networking.usePredictableInterfaceNames = lib.mkForce false;

      swapDevices = [
        {
          device = "/swap";
          size = 4096;
        }
      ];
    };
  };
}
