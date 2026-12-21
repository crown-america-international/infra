{
  server.rustdesk.nixos = {host, ...}: let
    fqdn = "${host.server.subdomain}.${host.server.domain}";
  in {
    services.rustdesk-server = {
      enable = true;
      openFirewall = false; # we scope ports to tailscale0 below

      # hbbs (ID/rendezvous server)
      signal = {
        enable = true;
        relayHosts = [fqdn];
        # Refuse unencrypted/unkeyed clients
        extraArgs = [
          "-k"
          "_"
        ];
      };

      # hbbr (relay server)
      relay = {
        enable = true;
        extraArgs = [
          "-k"
          "_"
        ];
      };
    };

    # hbbs: 21115 (NAT type test), 21116 TCP+UDP (ID/heartbeat), 21118 (web client)
    # hbbr: 21117 (relay), 21119 (web client)
    networking.firewall.interfaces.tailscale0 = {
      allowedUDPPorts = [21116];
      allowedTCPPorts = [
        21115
        21116
        21117
        21118
        21119
      ];
    };

    # Optional: expose the public key where other aspects/scripts can read it.
    # hbbs generates the keypair on first start in its state dir.
    environment.etc."rustdesk/README".text = ''
      Public key: /var/lib/private/rustdesk/id_ed25519.pub
      Clients: ID server = ${fqdn}, Relay server = ${fqdn}, Key = <contents of id_ed25519.pub>
    '';
  };
}
