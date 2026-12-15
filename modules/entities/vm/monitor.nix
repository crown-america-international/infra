{
  base,
  server,
  ...
}: {
  den.hosts.x86_64-linux.monitor = {
    tailscale.tag = "nixos-server";
    server.subdomain = "grafana";
  };

  den.aspects.monitor = {
    includes = [
      base.config.lxc
      server.monitor
    ];
  };
}
