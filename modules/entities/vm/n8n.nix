{
  base,
  disks,
  hardware,
  server,
  ...
}: {
  den.hosts.x86_64-linux.n8n = {
    tailscale.tag = "nixos-server";
    net.id = "7740ef21";
    zfs.disks.root = "/dev/sda";

    server = {
      subdomain = "n8n";
      proxy-port = 5678;
    };
  };

  den.aspects.n8n = {
    includes = [
      hardware.amd.cpu
      base.config.libvirt
      base.networking.dhcp
      base.virtualisation.docker
      disks.zfs.disks
      server.n8n
    ];
  };
}
