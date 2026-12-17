{base, ...}: {
  base.networking = {
    firewall.nixos.networking.nftables.enable = true;

    static = {
      includes = with base.networking.static; [
        ipv4
        ipv6
      ];

      ipv4.nixos = {host, ...}: {
        networking.interfaces.${host.net.interface} = {
          ipv4.addresses = [
            {
              address = host.net.v4.addr;
              prefixLength = host.net.v4.prefix;
            }
          ];
        };
      };

      ipv6.nixos = {
        host,
        lib,
        ...
      }: {
        networking.interfaces.${host.net.interface} = {
          ipv6.addresses = [
            {
              address = host.net.v6.addr;
              prefixLength = host.net.v6.prefix;
            }
          ];
        };

        boot.kernel.sysctl = {
          "net.ipv6.conf.${host.net.interface}.accept_ra" = 2; # accept RA (2 = even if forwarding is on)
          "net.ipv6.conf.${host.net.interface}.autoconf" = 0; # don't make SLAAC addresses
          "net.ipv6.conf.${host.net.interface}.use_tempaddr" = lib.mkForce 0;
        };
      };

      nixos = {
        config,
        host,
        lib,
        ...
      }: {
        networking = {
          useDHCP = false;
          interfaces.${host.net.interface}.useDHCP = false;
          defaultGateway = host.net.v4.gateway;

          nameservers = [
            host.net.v4.dns.primary
            host.net.v4.dns.secondary
          ];
        };

        services.samba.settings.global = lib.mkIf config.services.samba.enable {
          interfaces = "lo ${host.net.interface}";
          "bind interfaces only" = "yes";
        };
      };
    };

    bridge = let
      bridgeName = "br0";
    in {
      includes = with base.networking.bridge; [
        ipv4
        ipv6
      ];

      ipv4.nixos = {host, ...}: {
        networking.interfaces."${bridgeName}" = {
          ipv4.addresses = [
            {
              address = host.net.v4.addr;
              prefixLength = host.net.v4.prefix;
            }
          ];
        };
      };

      ipv6.nixos = {
        host,
        lib,
        ...
      }: {
        networking.interfaces.${bridgeName} = {
          ipv6.addresses = [
            {
              address = host.net.v6.addr;
              prefixLength = host.net.v6.prefix;
            }
          ];
        };

        boot.kernel.sysctl = {
          "net.ipv6.conf.${bridgeName}.accept_ra" = 2; # accept RA (2 = even if forwarding is on)
          "net.ipv6.conf.${bridgeName}.autoconf" = 0; # don't make SLAAC addresses
          "net.ipv6.conf.${bridgeName}.use_tempaddr" = lib.mkForce 0;
        };
      };

      nixos = {
        config,
        host,
        lib,
        ...
      }: {
        boot.kernel.sysctl = {
          "net.bridge.bridge-nf-call-iptables" = 0;
          "net.bridge.bridge-nf-call-ip6tables" = 0;
        };

        networking = {
          useDHCP = false;
          interfaces."${bridgeName}".useDHCP = false;
          bridges."${bridgeName}".interfaces = [host.net.interface];
          defaultGateway = host.net.v4.gateway;
          firewall.trustedInterfaces = ["${bridgeName}"];

          nameservers = [
            host.net.v4.dns.primary
            host.net.v4.dns.secondary
          ];
        };

        services.samba.settings.global = lib.mkIf config.services.samba.enable {
          interfaces = "lo ${bridgeName}";
          "bind interfaces only" = "yes";
        };
      };
    };

    dhcp.nixos = {
      networking.networkmanager.enable = true;

      preservation.preserveAt."/persist".directories = [
        "/var/lib/NetworkManager"
        "/etc/NetworkManager/system-connections"
      ];
    };
  };
}
