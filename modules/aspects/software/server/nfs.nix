{server, ...}: {
  server.nfs = {
    common.nixos = {
      config,
      lib,
      ...
    }: {
      networking.firewall.interfaces.${config.services.tailscale.interfaceName} = {
        allowedTCPPorts = [2049]; # NFSv4
      };

      services.nfs = {
        settings.nfsd.vers3 = false;
        server = {
          enable = true;
          exports = lib.mkBefore ''
            /export 100.64.0.0/10(rw,sync,fsid=0,crossmnt,no_subtree_check)
          '';
        };
      };
    };

    alldata = {
      includes = [server.nfs.common];
      nixos.services.nfs.server.exports = ''
        /export/alldata 100.64.0.0/10(rw,sync,sec=sys,no_root_squash,no_subtree_check)
      '';
    };

    alex = {
      includes = [server.nfs.common];
      nixos.services.nfs.server.exports = ''
        /export/alex 100.64.0.0/10(rw,sync,sec=sys,no_root_squash,no_subtree_check)
      '';
    };

    jellyfin = {
      includes = [server.nfs.common];
      nixos.services.nfs.server.exports = ''
        /export/jellyfin 100.64.0.0/10(rw,sync,sec=sys,no_root_squash,no_subtree_check)
      '';
    };
  };
}
