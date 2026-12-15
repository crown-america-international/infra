{
  base,
  server,
  ...
}: {
  den.hosts.x86_64-linux.mail = {
    server.subdomain = "mail";
    tailscale.tag = "nixos-server";
  };

  den.aspects.mail = {
    includes = [
      base.config.lxc
      server.email
    ];

    nixos = {
      config,
      host,
      ...
    }: {
      users.users.root.hashedPassword = "$y$j9T$F.xyDaxYyY5W59j71WJSS.$JLh08SyJdAmdGoiUZvfPyUpNshCfTUKYWXzwICuVB43";

      services.postfix.settings.master = {
        smtp.args = [
          "-o"
          "inet_protocols=ipv4"
        ];

        relay.args = [
          "-o"
          "inet_protocols=ipv4"
        ];
      };

      # add domains for bitwarden and grafana
      security.acme.certs."${host.server.subdomain}.${host.server.domain}" = {
        extraDomainNames = ["vault.${host.server.domain}"];
      };

      services.nginx = {
        virtualHosts.${config.services.grafana.settings.server.domain} = {
          forceSSL = true;
          useACMEHost = "${host.server.subdomain}.${host.server.domain}";
        };

        virtualHosts."vault.${host.server.domain}" = {
          forceSSL = true;
          useACMEHost = "${host.server.subdomain}.${host.server.domain}";
        };
      };
    };
  };
}
