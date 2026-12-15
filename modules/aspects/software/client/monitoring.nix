{
  den,
  server,
  ...
}: {
  client.monitoring.nixos = {
    config,
    host,
    lib,
    pkgs,
    ...
  }: let
    # Determine which host has been given the server.monitor aspect
    # only one host should ever be the monitor, so throws an error otherwise
    allHosts = lib.concatMap builtins.attrValues (builtins.attrValues den.hosts);
    monitorHosts = lib.filter (h: h.hasAspect server.monitor) allHosts;
    monitorHost = assert lib.assertMsg (
      lib.length monitorHosts == 1
    ) "expected exactly one host with server.monitor, found ${toString (lib.length monitorHosts)}";
      (lib.head monitorHosts).name;
  in {
    environment.systemPackages = [pkgs.lm_sensors];

    programs = {
      iftop.enable = true;
      iotop.enable = true;
      mtr.enable = true;
    };

    services.prometheus = {
      exporters.node = {
        enable = true;
        port = 9000;
        openFirewall = false;

        enabledCollectors = [
          "ethtool"
          "systemd"
        ];
      };
    };

    services.alloy.enable = true;
    systemd.services.alloy.serviceConfig.SupplementaryGroups = ["systemd-journal"];

    environment.etc."alloy/config.alloy".text = ''
      loki.relabel "journal" {
        forward_to = []

        rule {
          source_labels = ["__journal__systemd_unit"]
          target_label  = "unit"
        }
      }

      loki.source.journal "read" {
        forward_to    = [loki.write.central.receiver]
        relabel_rules = loki.relabel.journal.rules
        max_age       = "12h"
        labels        = {
          job  = "systemd-journal",
          host = "${host.name}",
        }
      }

      loki.write "central" {
        endpoint {
          url = "http://${monitorHost}:3100/loki/api/v1/push"
        }
      }
    '';

    #Allow metrics collection over tailscale only!
    networking.firewall.interfaces.${config.services.tailscale.interfaceName}.allowedTCPPorts = [
      config.services.prometheus.exporters.node.port
    ];
  };
}
