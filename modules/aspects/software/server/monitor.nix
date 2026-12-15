{
  base,
  inputs,
  den,
  server,
  ...
}: {
  server.monitor = {
    includes = [server.web];
    nixos = {
      config,
      lib,
      host,
      ...
    }: let
      secretsFile = "${inputs.self}/secrets/mail/grafana.yaml";
    in {
      sops.secrets = {
        "mail/grafana-password" = {
          sopsFile = secretsFile;
          owner = "grafana";
        };

        "api/grafana-key" = {
          sopsFile = secretsFile;
          owner = "grafana";
        };
      };

      services = {
        loki = {
          enable = true;
          configuration = {
            auth_enabled = false;
            server.http_listen_port = 3100;
            storage_config.filesystem.directory = "/var/lib/loki/chunks";

            common = {
              instance_addr = "127.0.0.1";
              path_prefix = "/var/lib/loki";
              replication_factor = 1;
              ring.kvstore.store = "inmemory";
            };

            compactor = {
              retention_enabled = true;
              delete_request_store = "filesystem";
              retention_delete_delay = "2h";
            };

            limits_config.retention_period = "15d";

            schema_config.configs = [
              {
                from = "2024-01-01";
                store = "tsdb";
                object_store = "filesystem";
                schema = "v13";
                index = {
                  prefix = "index_";
                  period = "24h";
                };
              }
            ];
          };
        };

        grafana = {
          enable = true;
          settings = {
            security.secret_key = "$__file{${config.sops.secrets."api/grafana-key".path}}";

            server = {
              domain = "${host.server.subdomain}.${host.server.domain}";
              root_url = "https://${host.server.subdomain}.${host.server.domain}/";
              http_addr = "127.0.0.1";
              http_port = 2342;
            };

            smtp = {
              enabled = true;
              host = "tailmail.${host.server.domain}:465";
              user = "grafana@${host.server.domain}";
              from_address = "grafana@${host.server.domain}";
              from_name = "Grafana";
              password = "$__file{${config.sops.secrets."mail/grafana-password".path}}";
            };
          };

          provision = {
            enable = true;

            datasources.settings.datasources = [
              {
                name = "Prometheus";
                type = "prometheus";
                url = "http://${config.services.prometheus.listenAddress}:${toString config.services.prometheus.port}";
                isDefault = true;
                editable = false;
              }

              {
                name = "Loki";
                type = "loki";
                url = "http://127.0.0.1:3100";
              }
            ];
          };
        };

        prometheus = let
          hosts = lib.concatMap builtins.attrValues (builtins.attrValues den.hosts);
          nextcloudHosts = lib.filter (h: h.hasAspect server.nextcloud) hosts;
          emailHosts = lib.filter (h: h.hasAspect server.email) hosts;
          sshdHosts = lib.filter (h: h.hasAspect server.ssh) hosts;
          zfsHosts = lib.filter (h: h.hasAspect base.zfs) hosts;
        in {
          enable = true;
          globalConfig.scrape_interval = "10s";
          retentionTime = "3d";

          scrapeConfigs = [
            # Basic data on all hosts
            {
              job_name = "node";
              static_configs = [
                {
                  # assembles a list of targets from all defined hosts
                  targets = map (h: "${h.name}:${toString config.services.prometheus.exporters.node.port}") hosts;
                }
              ];
            }

            {
              job_name = "nextcloud";
              static_configs = [
                {
                  # Filters "hosts" to just include ones running a nextcloud server
                  targets = map (h: "${h.name}:9205") nextcloudHosts;
                }
              ];
            }

            {
              job_name = "postfix";
              static_configs = [
                {
                  # Filters "hosts" to just include ones running a mail server
                  targets = map (h: "${h.name}:9154") emailHosts;
                }
              ];
            }

            {
              job_name = "fail2ban";
              static_configs = [
                {
                  # Filters "hosts" to just include ones running an ssh server
                  targets = map (h: "${h.name}:9191") sshdHosts;
                }
              ];
            }

            {
              job_name = "comin";
              static_configs = [
                {
                  targets = map (h: "${h.name}:4244") hosts;
                }
              ];
            }

            {
              job_name = "zfs";
              static_configs = [
                {
                  targets = map (h: "${h.name}:9134") zfsHosts;
                }
              ];
            }
          ];
        };

        nginx = {
          virtualHosts.${config.services.grafana.settings.server.domain} = {
            locations."/" = {
              proxyPass = "http://127.0.0.1:${toString config.services.grafana.settings.server.http_port}";
              proxyWebsockets = true;
              extraConfig = ''
                proxy_set_header Host ${config.services.grafana.settings.server.domain};
              '';
            };
          };
        };
      };

      networking.firewall.interfaces.${config.services.tailscale.interfaceName} = {
        allowedTCPPorts = [config.services.loki.configuration.server.http_listen_port];
      };
    };
  };
}
