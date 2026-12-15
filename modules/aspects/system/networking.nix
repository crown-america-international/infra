{base, ...}: {
  base.networking = {
    firewall.nixos.networking.nftables.enable = true;

    static = {
      includes = with base.networking.static; [ipv4];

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

      nixos = {host, ...}: {
        networking = {
          useDHCP = false;
          interfaces.${host.net.interface}.useDHCP = false;
          defaultGateway = host.net.v4.gateway;
        };
      };
    };

    bridge = let
      bridgeName = "br0";
    in {
      includes = with base.networking.bridge; [ipv4];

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

      nixos = {host, ...}: {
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
      };
    };

    dhcp.nixos = {user, ...}: {
      users.users.${user.name}.extraGroups = ["networkmanager"];
      networking.networkmanager.enable = true;

      preservation.preserveAt."/persist".directories = [
        "/var/lib/NetworkManager"
        "/etc/NetworkManager/system-connections"
      ];
    };
  };
}
