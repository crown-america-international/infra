{
  base,
  inputs,
  ...
}: {
  base.config.libvirt = {
    includes = [
      base.boot
      base.config
      base.config.server
    ];

    nixos = {
      imports = ["${inputs.nixpkgs}/nixos/modules/profiles/qemu-guest.nix"];
      boot.initrd.availableKernelModules = [
        "ahci"
        "xhci_pci"
        "virtio_pci"
        "sr_mod"
        "virtio_blk"
      ];
    };
  };
}
