{
  base,
  disks,
  hardware,
  server,
  ...
}: {
  den.hosts.x86_64-linux.backup-offsite = {
    graphics.driver = "i915";

    backup.dataset = "offsite-backup";

    proc = {
      cores = 2;
      threads = 4;
    };

    tailscale.tag = "nixos-server";

    zfs = {
      mode = "mirror";
      disks = {
        a = "/dev/disk/by-id/ata-Samsung_SSD_870_EVO_500GB_S6PXNJ0W502007L";
        b = "/dev/disk/by-id/ata-Samsung_SSD_870_EVO_500GB_S6PXNM0W405992H";
      };
    };
  };

  den.aspects.backup-offsite = {
    host,
    lib,
    ...
  }: {
    includes = [
      base.boot
      base.config
      base.config.server
      base.networking.dhcp
      base.zfs.nh

      disks.zfs.disks
      disks.zfs.swap

      hardware.intel

      server.backup
    ];

    nixos = {
      boot.zfs.extraPools = [host.backup.dataset];
      users.users.root.hashedPassword = lib.mkForce "$y$j9T$felJGTBlz4M39PLg/IMWV/$O1AhmoTBAKegdGcxIVv55zw70pwvLBQO.IKnVVvotX3";
    };
  };
}
