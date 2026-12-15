{
  base.networking.tailscale = {
    nixos = {
      config,
      lib,
      host,
      pkgs,
      ...
    }: {
      boot = {
        initrd.systemd.network.wait-online.enable = false;
        # required for exit node support and subnet routing
        kernel.sysctl = {
          "net.ipv4.ip_forward" = 1;
          "net.ipv6.conf.all.forwarding" = 1;
        };
      };

      services.tailscale.enable = true;

      networking.firewall = {
        enable = true;

        #Fix for Exit nodes
        checkReversePath = "loose";

        trustedInterfaces = [config.services.tailscale.interfaceName];
        allowedUDPPorts = [config.services.tailscale.port];
      };

      preservation.preserveAt."/persist".directories = lib.mkIf (!host.tailscale.ephemeral) [
        "/var/lib/tailscale"
      ];

      systemd = {
        network.wait-online.enable = false;

        services = {
          tailscaled.serviceConfig.Environment = ["TS_DEBUG_FIREWALL_MODE=nftables"];

          tailscale-logout = lib.mkIf host.tailscale.ephemeral {
            description = "Log out of Tailscale on shutdown";
            wantedBy = ["multi-user.target"];

            # Stop order is the reverse of start order, so this unit stops
            # before tailscaled and before the network goes down.
            after = [
              "tailscaled.service"
              "network-online.target"
            ];
            wants = ["network-online.target"];
            requires = ["tailscaled.service"];

            serviceConfig = {
              Type = "oneshot";
              RemainAfterExit = true;
              ExecStart = "${pkgs.coreutils}/bin/true";
              ExecStop = "-${config.services.tailscale.package}/bin/tailscale logout";
              TimeoutStopSec = 15;
            };
          };
        };
      };
    };
  };
}
