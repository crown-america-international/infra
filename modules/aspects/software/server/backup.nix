{inputs, ...}: {
  server.backup.nixos = let
    hypervisor-host = "caisrv";
    hypervisor-tank = "maindata";
    fileserver-host = "fileserver";
    fileserver-tank = "filestorage";
  in
    {
      config,
      host,
      ...
    }: {
      sops.secrets.backup-ssh-key = {
        sopsFile = "${inputs.self}/secrets/backup.yaml";
        owner = config.services.syncoid.user; # "syncoid" by default
        group = config.services.syncoid.group;
        mode = "0400";
      };

      services = {
        syncoid = {
          enable = true;
          interval = "hourly";
          sshKey = config.sops.secrets.backup-ssh-key.path;

          commands = {
            "${hypervisor-host}-data" = {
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

            "${fileserver-host}-data-smb" = {
              source = "backup@${fileserver-host}:${fileserver-tank}/smb";
              target = "${host.backup.dataset}/${fileserver-host}/${fileserver-tank}/smb";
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

            "${fileserver-host}-data-users" = {
              source = "backup@${fileserver-host}:${fileserver-tank}/users";
              target = "${host.backup.dataset}/${fileserver-host}/${fileserver-tank}/users";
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

      programs.ssh.knownHosts = {
        "${hypervisor-host}".publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKN0zI8gSzJ+AalsdG90iVjrlT44AGeQTf4YaiZM/Vbx";
        "${fileserver-host}".publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFpQs2xx5G8oHYb5OpLgtEUwwLtZK/FgUobaGVAAsQd7";
      };
    };
}
