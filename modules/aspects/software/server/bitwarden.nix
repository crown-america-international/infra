{
  inputs,
  server,
  ...
}: {
  server.bitwarden = {
    includes = [server.web];
    nixos = {
      config,
      host,
      ...
    }: let
      secretsFile = "${inputs.self}/secrets/mail/bitwarden.yaml";
    in {
      sops.secrets = {
        "api/bitwarden-token" = {
          sopsFile = secretsFile;
        };

        "mail/bitwarden-password" = {
          sopsFile = secretsFile;
        };
      };

      sops.templates.bitwarden-env = {
        owner = "vaultwarden";
        content = ''
          ADMIN_TOKEN='${config.sops.placeholder."api/bitwarden-token"}'
          SMTP_PASSWORD=${config.sops.placeholder."mail/bitwarden-password"}
        '';
      };

      services = {
        vaultwarden = {
          enable = true;
          backupDir = "/var/local/vaultwarden/backup";
          environmentFile = config.sops.templates.bitwarden-env.path;

          config = {
            # Refer to https://github.com/dani-garcia/vaultwarden/blob/main/.env.template
            DOMAIN = "https://vault.${host.server.domain}";
            SIGNUPS_ALLOWED = false;

            ROCKET_ADDRESS = "127.0.0.1";
            ROCKET_PORT = 8222;
            ROCKET_LOG = "critical";

            # https://github.com/dani-garcia/vaultwarden/wiki/SMTP-configuration
            SMTP_HOST = "tailmail.${host.server.domain}";
            SMTP_PORT = 465;
            SMTP_SECURITY = "force_tls";
            SMTP_USERNAME = "bitwarden@${host.server.domain}";

            SMTP_FROM = "bitwarden@${host.server.domain}";
            SMTP_FROM_NAME = "Bitwarden No-Reply";
          };
        };

        nginx.virtualHosts."vault.${host.server.domain}" = {
          forceSSL = true;
          locations."/" = {
            proxyPass = "http://127.0.0.1:${toString config.services.vaultwarden.config.ROCKET_PORT}";
            proxyWebsockets = true;
          };
        };
      };
    };
  };
}
