{
  base,
  server,
  ...
}: {
  den.hosts.x86_64-linux.git = {
    tailscale.tag = "nixos-server";
    server = {
      subdomain = "git";
      proxy-port = 3000;
    };
  };

  den.aspects.git = {
    includes = [
      base.config.lxc
      server.git
      server.git.runner
    ];
  };
}
