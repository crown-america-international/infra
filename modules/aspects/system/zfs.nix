{
  base,
  den,
  ...
}: {
  base.zfs = {
    includes = with base.zfs; [
      config
      # kernel
      monitor
      nh
      validate
    ];

    config.nixos = {
      boot.zfs.forceImportRoot = false;

      services.zfs = {
        autoScrub.enable = true;
        trim.enable = true;
      };

      services.sanoid = {
        enable = true;

        templates.default = {
          hourly = 36;
          daily = 30;
          monthly = 3;
          yearly = 0;
          autosnap = true;
          autoprune = true;
        };
      };
    };

    #Selects latest kernel with ZFS support
    kernel.nixos = {
      config,
      lib,
      pkgs,
      ...
    }: let
      zfsCompatibleKernelPackages =
        lib.filterAttrs (
          name: kernelPackages:
            (builtins.match "linux_[0-9]+_[0-9]+" name)
            != null
            && (builtins.tryEval kernelPackages).success
            && (!kernelPackages.${config.boot.zfs.package.kernelModuleAttribute}.meta.broken)
        )
        pkgs.linuxKernel.packages;
      latestKernelPackage = lib.last (
        lib.sort (a: b: (lib.versionOlder a.kernel.version b.kernel.version)) (
          builtins.attrValues zfsCompatibleKernelPackages
        )
      );
    in {
      # Note this might jump back and forth as kernels are added or removed.
      boot.kernelPackages = lib.mkForce latestKernelPackage;
    };

    monitor.nixos = {config, ...}: {
      services.prometheus.exporters.zfs = {
        enable = true;
        port = 9134;
      };

      networking.firewall.interfaces.${config.services.tailscale.interfaceName}.allowedTCPPorts = [
        config.services.prometheus.exporters.zfs.port
      ];
    };

    nh.nixos = {
      host,
      lib,
      user,
      pkgs,
      ...
    }: {
      #Check if user has snapshot creation permissions
      system.activationScripts.zfsSnapPerms.text = ''
        #${pkgs.bash}/bin/bash

        # Get current Permissions list
        HAS_PERMS=$(${pkgs.zfs}/bin/zfs allow ${host.zfs.pool}/nixos/nix | grep -w "\b${user.name}\b" | cut -d ' ' -f3)

        # Apply correct permissions if they are missing from list
        if ! [[ "$HAS_PERMS" == *"snapshot"* && "$HAS_PERMS" == *"destroy"* && "$HAS_PERMS" == *"mount"* ]]; then
          ${pkgs.zfs}/bin/zfs allow ${user.name} destroy,snapshot,mount ${host.zfs.pool}/nixos/nix
        fi
      '';

      environment.systemPackages = [
        (pkgs.writeShellScriptBin "nh-zfs" ''
          set -euo pipefail

          ${pkgs.nh}/bin/nh "$@"

          GENERATION=$(readlink /nix/var/nix/profiles/system | grep -oP '(?<=system-)\d+')
          SNAP_NAME="${host.zfs.pool}/nixos/nix@gen$GENERATION"
          SNAP_LIST=$(${pkgs.zfs}/bin/zfs list -H -o name -t snapshot -S creation -r "${host.zfs.pool}/nixos/nix" | grep "@gen" || true)
          SURVIVING_GENS=$(find /nix/var/nix/profiles/ -maxdepth 1 -name 'system-*-link' | grep -oP 'system-\K\d+(?=-link)')

          #If this was an nh "os", or "home", or "darwin", create a snapshot
          if [[ "$*" == *"os"* || "$*" == *"home"* || "$*" == *"darwin"* ]]; then
            if [[ "$SNAP_LIST" == *"$SNAP_NAME"* ]]; then
              printf "\e[32m>\e[0m \e[1;37mInfo:\e[0m ZFS Snapshot already exists (\e[32mGeneration $GENERATION\e[0m)\n"
            else
              printf "\e[32m>\e[0m Creating ZFS Snapshot (\e[32mGeneration $GENERATION\e[0m)\n"
              ${pkgs.zfs}/bin/zfs snapshot "$SNAP_NAME"
            fi
          fi

          # If this was "nh clean all"
          if [[ "$*" == *"clean"* && "$*" == *"all"* ]]; then
            printf "\n\e[32m>\e[0m Pruning old ZFS snapshots\n"

            echo "$SNAP_LIST" | while read -r snap; do
              [[ -z "$snap" ]] && continue
              SNAP_GEN=$(echo "$snap" | grep -oP '@gen\K\d+')
              if grep -qx "$SNAP_GEN" <<< "$SURVIVING_GENS"; then
                printf -- "- \e[0;32mOK\e[0m  "
                printf "$snap\n"
              elif ! grep -qx "$SNAP_GEN" <<< "$SURVIVING_GENS"; then
                printf -- "- \e[0;31mDEL\e[0m "
                printf "$snap\n"
                sudo ${pkgs.zfs}/bin/zfs destroy "$snap"
              fi
            done
          fi
        '')
      ];

      programs = {
        fish.shellAliases = {
          update = lib.mkForce "nh-zfs os switch --update --ask";
          rebuild = lib.mkForce "nh-zfs os switch --ask";
          cleanup = lib.mkForce "nh-zfs clean all";
        };

        zsh.shellAliases = {
          update = lib.mkForce "nh-zfs os switch --update --ask";
          rebuild = lib.mkForce "nh-zfs os switch --ask";
          cleanup = lib.mkForce "nh-zfs clean all";
        };
      };
    };

    validate.nixos = {
      host,
      lib,
      ...
    }: let
      n = builtins.length (builtins.attrNames host.zfs.disks);
      minDisks = {
        "" = 1;
        mirror = 2;
        raidz = 2;
        raidz1 = 2;
        raidz2 = 3;
        raidz3 = 4;
      };

      #Host id uniqueness validation
      allHosts = lib.concatMap builtins.attrValues (builtins.attrValues den.hosts);
      withId = lib.filter (h: h.net.id != null && h.net.id != "null") allHosts;
      byId = lib.groupBy (h: toString h.net.id) withId;
      duplicates = lib.filterAttrs (_: hosts: lib.length hosts > 1) byId;
      describe = id: hosts: "${id}: ${lib.concatMapStringsSep ", " (h: h.name) hosts}";
    in {
      assertions = [
        {
          assertion = n >= minDisks.${host.zfs.mode};
          message = "zfs.mode \"${host.zfs.mode}\" needs at least ${
            toString minDisks.${host.zfs.mode}
          } disks in zfs.disks, found ${toString n}.";
        }

        {
          assertion = host.zfs.mode == "" -> n == 1;
          message = "zfs.disks has ${toString n} entries but zfs.mode is empty, which would create a stripe with no redundancy. Set zfs.mode explicitly.";
        }

        {
          assertion = duplicates == {};
          message =
            "Duplicate hostIds found: " + lib.concatStringsSep "; " (lib.mapAttrsToList describe duplicates);
        }
      ];
    };
  };
}
