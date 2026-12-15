{inputs, ...}: {
  base.config.update.nixos = {
    config,
    host,
    ...
  }: {
    imports = [inputs.comin.nixosModules.comin];
    services.comin = {
      enable = true;
      debug = false;
      remotes = [
        {
          name = "origin";
          url = "${host.git.repo}";

          branches = {
            main.name = "main";
            testing.name = "testing";
          };
        }
      ];

      exporter = {
        port = 4244;
        openFirewall = false;
      };
    };

    networking.firewall.interfaces.${config.services.tailscale.interfaceName} = {
      allowedTCPPorts = [config.services.comin.exporter.port];
    };
  };
}
