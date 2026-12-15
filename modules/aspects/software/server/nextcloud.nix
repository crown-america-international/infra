{
  inputs,
  server,
  ...
}: {
  server.nextcloud = {
    includes = [server.web];
    nixos = {
      config,
      host,
      pkgs,
      ...
    }: {
      networking.firewall.interfaces.${config.services.tailscale.interfaceName} = {
        allowedUDPPorts = [443];
        allowedTCPPorts = [
          config.services.prometheus.exporters.nextcloud.port
          80
          443
        ];
      };

      preservation.preserveAt."/persist".directories = [
        {
          directory = "/var/lib/nextcloud";
          mode = "0750";
          user = "nextcloud";
          group = "nextcloud";
        }
      ];

      sops.secrets = let
        secretFile = "${inputs.self}/secrets/nextcloud.yaml";
      in {
        "api/nextcloud/exporter-token" = {
          sopsFile = secretFile;
          owner = config.services.prometheus.exporters.nextcloud.user;
        };

        "mail/nextcloud-password" = {
          sopsFile = secretFile;
        };
      };

      sops.templates."nextcloud-secrets.json" = {
        owner = "nextcloud";
        content = builtins.toJSON {
          mail_smtppassword = config.sops.placeholder."mail/nextcloud-password";
        };
      };

      services = {
        prometheus.exporters.nextcloud = {
          enable = true;
          url = "https://${config.services.nextcloud.hostName}";
          tokenFile = config.sops.secrets."api/nextcloud/exporter-token".path;
          port = 9205;
          openFirewall = false;
        };

        nextcloud = {
          enable = true;
          extraAppsEnable = true;
          package = pkgs.nextcloud35;
          https = true;
          maxUploadSize = "5120M";

          hostName = "${host.server.subdomain}.${host.server.domain}";
          configureRedis = true;

          config.dbtype = "sqlite";

          secretFile = config.sops.templates."nextcloud-secrets.json".path;

          settings = {
            # Some sane defaults required to satisfy Nextcloud configuration check
            maintenance_window_start = 1;

            default_phone_region = "US";
            log_type = "systemd";
            serverid = 0;

            mail_domain = host.server.domain;
            mail_from_address = "cloud";

            mail_smtpmode = "smtp";
            mail_smtphost = "tailmail.${host.server.domain}";
            mail_smtpport = 465;
            mail_smtpauth = true;
            mail_smtpname = "cloud@${host.server.domain}";
            mail_smtpsecure = "ssl";
          };

          # all builtin extraApps are listed here
          # https://github.com/NixOS/nixpkgs/blob/0d7bf2685cc69bcb51430bbc0493e221f9c21c2d/pkgs/servers/nextcloud/packages/34.json
          extraApps = {
            inherit
              (config.services.nextcloud.package.packages.apps)
              checksum
              cookbook
              contacts
              calendar
              mail
              notes
              news
              tasks
              ;
          };
        };
      };

      systemd.services.nextcloud-exporter-token = {
        description = "Set Nextcloud serverinfo token for the Prometheus exporter";
        wantedBy = ["multi-user.target"];
        after = ["nextcloud-setup.service"];
        requires = ["nextcloud-setup.service"];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
        };
        script = ''
          ${config.services.nextcloud.occ}/bin/nextcloud-occ \
            config:app:set serverinfo token \
            --value "$(cat ${config.sops.secrets."api/nextcloud/exporter-token".path})"
        '';
      };
    };
  };
}
