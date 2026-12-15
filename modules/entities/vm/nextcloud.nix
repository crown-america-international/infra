{
  base,
  server,
  ...
}: {
  den.hosts.x86_64-linux.nextcloud = {
    tailscale.tag = "nixos-server";

    server.subdomain = "cloud";
  };

  den.aspects.nextcloud = {
    includes = [
      base.config.lxc
      server.nextcloud
    ];
  };
}
