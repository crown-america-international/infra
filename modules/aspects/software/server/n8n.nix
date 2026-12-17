{
  inputs,
  server,
  ...
}: {
  server.n8n = {
    includes = [server.web.proxy.plain];

    nixos = {
      config,
      host,
      ...
    }: let
      fqdn = "${host.server.subdomain}.${host.server.domain}";
    in {
      preservation.preserveAt."/persist".directories = [
        "/var/lib/n8n"
      ];
      sops = {
        secrets.n8n-encryption-key = {
          sopsFile = "${inputs.self}/secrets/n8n.yaml";
        };
      };

      sops.templates.n8n-env.content = ''
        N8N_ENCRYPTION_KEY=${config.sops.placeholder.n8n-encryption-key}
      '';

      virtualisation.docker.enable = true;
      virtualisation.oci-containers = {
        backend = "docker";
        containers.n8n = {
          image = "docker.n8n.io/n8nio/n8n:latest"; # pin a version in practice
          ports = ["127.0.0.1:${toString host.server.proxy-port}:${toString host.server.proxy-port}"];
          volumes = ["/var/lib/n8n:/home/node/.n8n"];
          environmentFiles = [config.sops.templates.n8n-env.path];
          environment = {
            N8N_HOST = fqdn;
            N8N_PROTOCOL = "https";
            N8N_PORT = "${toString host.server.proxy-port}";
            WEBHOOK_URL = "https://${fqdn}/";
            N8N_PROXY_HOPS = "1"; # trust X-Forwarded-* from nginx
            N8N_COMMUNITY_PACKAGES_ENABLED = "true";
            N8N_UNVERIFIED_PACKAGES_ENABLED = "true";
            GENERIC_TIMEZONE = config.time.timeZone;
            TZ = config.time.timeZone;
          };
        };
      };

      # The container runs as the "node" user (uid 1000)
      systemd.tmpfiles.rules = ["d /var/lib/n8n 0750 1000 1000 -"];
    };
  };
}
