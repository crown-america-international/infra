{
  inputs,
  server,
  ...
}: {
  server.git = {
    includes = [server.web.proxy.plain];
    runner.nixos = {
      config,
      host,
      pkgs,
      ...
    }: let
      fqdn = "${host.server.subdomain}.${host.server.domain}";
    in {
      sops.secrets."api/forgejo-runner/token" = {
        sopsFile = "${inputs.self}/secrets/forgejo.yaml";
      };

      services.forgejo-runner = {
        instances.nix = {
          enable = true;

          secrets.server.connections.default.token_url = config.sops.secrets."api/forgejo-runner/token".path;

          settings = {
            runner.labels = ["nix:host"];
            server.connections.default = {
              uuid = "03d88291-fe65-4937-a74d-67d414e3e35e";
              url = "https://${fqdn}";
            };
          };

          hostPackages = with pkgs; [
            bash
            coreutils
            curl
            gawk
            gitMinimal
            gnused
            nodejs
            wget
            nix
          ];
        };
      };
    };

    nixos = {host, ...}: let
      fqdn = "${host.server.subdomain}.${host.server.domain}";
    in {
      services.forgejo = {
        enable = true;
        database.type = "sqlite3";
        lfs.enable = true;

        settings = {
          server = {
            DOMAIN = fqdn;
            ROOT_URL = "https://${fqdn}/";
            HTTP_ADDR = "127.0.0.1";
            HTTP_PORT = host.server.proxy-port;
            SSH_DOMAIN = fqdn;
            SSH_PORT = 22;
          };
          service.DISABLE_REGISTRATION = false;
          session.COOKIE_SECURE = true;
          actions.ENABLED = true;
        };
      };

      networking.firewall.interfaces.tailscale0.allowedTCPPorts = [22];
    };
  };
}
