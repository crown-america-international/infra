{
  base,
  disks,
  hardware,
  server,
  ...
}: {
  den.hosts.x86_64-linux.webprod = {
    tailscale.tag = "nixos-server";
    zfs.disks.root = "/dev/sda";
    server.subdomain = "www";

    net = {
      id = "dd84b2b2";
      interface = "enp1s0";
      v6.addr = "2605:a601:f203:cb04::e4";

      v4 = {
        addr = "23.228.162.228";
        gateway = "23.228.162.225";
      };
    };
  };

  den.aspects.webprod = {
    includes = [
      hardware.amd.cpu
      base.config.libvirt
      base.networking.static
      base.virtualisation.docker
      disks.zfs.disks
      server.web
    ];

    nixos = {host, ...}: {
      fileSystems."/var/www/crown-america" = {
        device = "crown-america";
        fsType = "9p";
        options = [
          "trans=virtio"
          "version=9p2000.L"
          "ro"
          "nofail"
        ];
      };

      services.nginx.virtualHosts = {
        "${host.server.domain}" = {
          forceSSL = true;
          enableACME = true;
          root = "/var/www/crown-america";
        };

        "${host.server.subdomain}.${host.server.domain}" = {
          root = "/var/www/crown-america";
        };
      };
    };
  };
}
