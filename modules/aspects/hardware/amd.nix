{hardware, ...}: {
  hardware.amd = {
    includes = [
      hardware.amd.cpu
      hardware.amd.cpu.pstate
      hardware.firmware
    ];
    cpu = {
      pstate.nixos = {
        config,
        lib,
        ...
      }: let
        kver = config.boot.kernelPackages.kernel.version;
      in {
        boot = lib.mkMerge [
          (lib.mkIf ((lib.versionAtLeast kver "5.17") && (lib.versionOlder kver "6.1")) {
            kernelParams = ["initcall_blacklist=acpi_cpufreq_init"];
            kernelModules = ["amd-pstate"];
          })

          (lib.mkIf ((lib.versionAtLeast kver "6.1") && (lib.versionOlder kver "6.3")) {
            kernelParams = ["amd_pstate=passive"];
          })

          (lib.mkIf (lib.versionAtLeast kver "6.3") {
            kernelParams = ["amd_pstate=active"];
          })
        ];
      };

      nixos = {
        config,
        lib,
        ...
      }: {
        nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
        hardware.cpu.amd.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;

        boot = {
          extraModulePackages = [config.boot.kernelPackages.zenpower];
          extraModprobeConfig = "options kvm_amd nested=1";
          blacklistedKernelModules = ["k10temp sp5100_tco"];
          kernelParams = [
            "nowatchdog"
            "nmi_watchdog=0"
          ];

          kernelModules = [
            "kvm-amd"
            "zenpower"
          ];
        };
      };
    };

    gpu = {
      overclocking.nixos = {
        boot.kernelParams = ["amdgpu.ppfeaturemask=0xffffffff"];
        services.lact.enable = true;
      };

      nixos = {host, ...}: {
        environment.variables.AMD_VULKAN_ICD = host.graphics.driver;
        nixpkgs.config.rocmSupport = true;

        hardware = {
          amdgpu = {
            opencl.enable = true;
            initrd.enable = true;
          };

          graphics = {
            enable = true;
            enable32Bit = true;
          };
        };
      };
    };
  };
}
