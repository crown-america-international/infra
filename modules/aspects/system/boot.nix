{inputs, ...}: {
  base.boot.nixos = {
    pkgs,
    lib,
    ...
  }: {
    environment.systemPackages = [pkgs.sbctl];
    preservation.preserveAt."/persist".directories = ["/var/lib/sbctl"];
    imports = [inputs.bootvine.nixosModules.default];

    services.bootvine.enable = true;

    boot = {
      tmp.cleanOnBoot = true;

      consoleLogLevel = 3;
      kernelParams = [
        "quiet"
        "splash"
        "rd.udev.log_level=3"
        "rd.systemd.show_status=auto"
      ];

      loader = {
        efi.canTouchEfiVariables = true;
        timeout = lib.mkDefault 5;

        limine = {
          enable = true;
          efiSupport = true;
          enableEditor = false;
          maxGenerations = 3;

          # comin creates a separate profile, set that as the default
          extraConfig = ''
            quiet: yes
          '';

          secureBoot = {
            enable = true;
            autoGenerateKeys = false;

            autoEnrollKeys = {
              enable = false;
              extraArgs = [
                "--microsoft"
                "--firmware-builtin"
              ];
            };
          };
        };
      };
    };
  };
}
