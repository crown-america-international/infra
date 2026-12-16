{
  base,
  disks,
  hardware,
  server,
  ...
}: {
  den.hosts.x86_64-linux.backup-onsite = {
    graphics.driver = "i915";

    backup.dataset = "onsite-backup";

    net = {
      id = "4a98920e";
      interface = "bond0";
      v6.addr = "2605:a601:f203:cb00::19";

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

  den.aspects.backup-onsite = {host, ...}: {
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

    nixos = {
      boot.zfs.extraPools = [host.backup.dataset];
      networking.bonds.bond0 = {
        interfaces = [
          "enp1s0f0np0"
          "enp0s31f6"
        ];

        driverOptions = {
          mode = "active-backup"; # LACP; the switch ports must be configured for it
          miimon = "100"; # link check interval in ms
          primary = "enp1s0f0np0";
        };
      };
    };
  };
}
