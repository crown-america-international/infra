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

    net = {
      id = "4e98920e";
      interface = "enp1s0f0np0";

      v4 = {
        addr = "192.168.0.25";
        gateway = "192.168.0.1";
      };
    };

    proc = {
      cores = 2;
      threads = 4;
    };

    tailscale.tag = "nixos-server";

    zfs = {
      mode = "mirror";
      disks = {
        a = "/dev/disk/by-id/nvme-Samsung_SSD_980_PRO_with_Heatsink_1TB_S6WSNS0W304802X";
        b = "/dev/disk/by-id/nvme-Samsung_SSD_980_PRO_with_Heatsink_1TB_S6WSNS0W304810B";
      };
    };
  };

  den.aspects.backup-offsite = {host, ...}: {
    includes = [
      base.boot
      base.config
      base.config.server
      base.networking.bridge
      base.zfs.nh

      disks.zfs.disks
      disks.zfs.swap

      hardware.intel

      server.backup
    ];
    nixos.boot.zfs.extraPools = [host.backup.dataset];
  };
}
