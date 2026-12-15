{base, ...}: {
  base.tools = {
    includes = [base.tools.dev];

    nixos = {
      lib,
      pkgs,
      ...
    }: let
      nhPkgs = with pkgs; [
        nix-output-monitor
        nvd
      ];

      miscPkgs = with pkgs; [
        dig
        git
        jq
        lsof
        pciutils
        usbutils
        ntfsprogs
      ];
    in {
      environment.systemPackages = nhPkgs ++ miscPkgs;

      programs = {
        nh = {
          enable = true;
          flake = "/etc/nixos";

          clean = {
            enable = true;
            dates = "daily";
            extraArgs = "--keep-since 4d --keep 3";
          };
        };

        fish.shellAliases = {
          update = lib.mkDefault "nh os switch --bypass-root-check --update --ask";
          cleanup = lib.mkDefault "nh clean all";
          rebuild = lib.mkDefault "nh os switch --bypass-root-check --ask";
        };
      };
    };
  };
}
