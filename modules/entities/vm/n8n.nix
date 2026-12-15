{
  base,
  disks,
  hardware,
  server,
  ...
}: {
  den.hosts.x86_64-linux.n8n = {
    tailscale.tag = "nixos-server";
    zfs.disks.root = "/dev/vda";

    server = {
      subdomain = "n8n";
      proxy-port = 5678;
    };
  };

  den.aspects.n8n = {
    includes = [
      base.config.lxc
      hardware.amd.cpu
      base.config.libvirt
      base.networking.dhcp
      disks.zfs.disks
      server.n8n
    ];
  };
}
