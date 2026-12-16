{
  base,
  disks,
  hardware,
  server,
  ...
}: {
  den.hosts.x86_64-linux.n8n = {
    tailscale.tag = "nixos-server";
    zfs.disks.root = "/dev/sda";

    net = {
      id = "7740ef21";
      interface = "enp1s0";
      v6.addr = "2605:a601:f203:cb04::e5";

      v4 = {
        addr = "23.228.162.229";
        gateway = "23.228.162.225";
      };
    };

    server = {
      subdomain = "n8n";
      proxy-port = 5678;
    };
  };

  den.aspects.n8n = {
    includes = [
      hardware.amd.cpu
      base.config.libvirt
      base.networking.static
      base.virtualisation.docker
      disks.zfs.disks
      server.n8n
    ];
    nixos = {
      networking.interfaces.ens3 = {
        ipv6.addresses = [
          {
            address = "2605:a601:f203:cb04::e5";
            prefixLength = 64;
          }
        ];
      };
    };
  };
}
