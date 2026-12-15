# Pull replication
{
  server.backup.nixos = let
    hypervisor-host = "caisrv";
    hypervisor-tank = "maindata";
  in
    {host, ...}: {
      services = {
        syncoid = {
          enable = true;
          interval = "hourly";
          sshKey = "/var/lib/syncoid/id_ed25519"; # or a sops-nix secret path

          commands."ubuntu-data" = {
            source = "backup@${hypervisor-host}:${hypervisor-tank}";
            target = "${host.backup.dataset}/${hypervisor-host}/${hypervisor-tank}";
            recursive = true;
            sendOptions = "c"; # compressed send
            recvOptions = "u o readonly=on"; # don't mount, keep the copy read-only
            extraArgs = ["--no-sync-snap"]; # replicate sanoid's snapshots, don't create extra ones
            localTargetAllow = [
              "change-key"
              "compression"
              "create"
              "mount"
              "mountpoint"
              "receive"
              "rollback"
              "readonly"
            ];
          };
        };

        sanoid = {
          enable = true;
          templates.backup = {
            autosnap = false;
            autoprune = true;
            hourly = 24;
            daily = 60;
            monthly = 12;
            yearly = 2;
          };
          datasets."${host.backup.dataset}/${hypervisor-host}" = {
            useTemplate = ["backup"];
            recursive = true;
          };
        };
      };

      programs.ssh.knownHosts."${hypervisor-host}".publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKN0zI8gSzJ+AalsdG90iVjrlT44AGeQTf4YaiZM/Vbx";
    };
}
