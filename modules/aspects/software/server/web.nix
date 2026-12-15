{server, ...}: {
  server.web = {
    proxy = {
      includes = [server.web];
      nixos = {host, ...}: {
        services.nginx = {
          recommendedProxySettings = true;
          virtualHosts."${host.server.subdomain}.${host.server.domain}".locations."/" = {
            proxyWebsockets = true;
            extraConfig = ''
              proxy_buffering off;
              client_max_body_size 512M;
            '';
          };
        };
      };

      secure = {
        includes = [server.web.proxy];
        nixos = {
          host,
          lib,
          ...
        }: {
          services.nginx.virtualHosts."${host.server.subdomain}.${host.server.domain}".locations."/" = {
            proxyPass = lib.mkDefault "https://127.0.0.1:${toString host.server.proxy-port}";
            extraConfig = ''
              proxy_ssl_verify off;
              proxy_ssl_server_name on;
            '';
          };
        };
      };

      plain = {
        includes = [server.web.proxy];
        nixos = {
          host,
          lib,
          ...
        }: {
          services.nginx.virtualHosts."${host.server.subdomain}.${host.server.domain}".locations."/" = {
            proxyPass = lib.mkDefault "http://127.0.0.1:${toString host.server.proxy-port}";
          };
        };
      };
    };

    nixos = {host, ...}: let
      fqdn = "${host.server.subdomain}.${host.server.domain}";
    in {
      security.acme = {
        acceptTerms = true;
        defaults.email = "alex.coukoulis@${host.server.domain}";
      };

      services.nginx = {
        enable = true;
        recommendedTlsSettings = true;
        recommendedGzipSettings = true;
        recommendedOptimisation = true;
        sslProtocols = "TLSv1.3";

        virtualHosts."${fqdn}" = {
          forceSSL = true;
          enableACME = true;
        };
      };

      networking.firewall.allowedTCPPorts = [
        80
        443
      ];
    };
  };
}
