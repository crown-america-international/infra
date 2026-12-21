{
  server.ssh.nixos = {
    config,
    lib,
    ...
  }: {
    services = {
      fail2ban.enable = true;

      prometheus.exporters.fail2ban = {
        enable = true;
        host = "0.0.0.0";
        port = 9191;
      };

      openssh = {
        enable = true;
        openFirewall = false;

        settings = {
          PasswordAuthentication = false;
          KbdInteractiveAuthentication = false;
          PubkeyAuthentication = true;
          PermitRootLogin = lib.mkDefault "no";
          MaxAuthTries = 3;
          PerSourcePenalties = "crash:90s authfail:15s max:86400s";
          KexAlgorithms = ["mlkem768x25519-sha256"];
        };
      };
    };

    networking.firewall = {
      allowedTCPPorts = config.services.openssh.ports;

      #Prometheus collection over tailscale only
      interfaces.${config.services.tailscale.interfaceName}.allowedTCPPorts = [
        config.services.prometheus.exporters.fail2ban.port
      ];
    };
  };
}
