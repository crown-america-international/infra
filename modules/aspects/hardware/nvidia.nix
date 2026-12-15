{hardware, ...}: {
  hardware.nvidia = {
    docker = {
      includes = [hardware.nvidia];

      nixos = {
        virtualisation.docker.enableNvidia = true;
        hardware.nvidia-container-toolkit.enable = true;
      };
    };

    nixos = {config, ...}: {
      services.xserver.videoDrivers = ["nvidia"];

      hardware = {
        graphics = {
          enable = true;
          enable32Bit = true;
        };

        nvidia = {
          open = true;
          modesetting.enable = true;
          nvidiaSettings = true;
          package = config.boot.kernelPackages.nvidiaPackages.stable;
        };
      };
    };
  };
}
