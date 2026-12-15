{hardware, ...}: {
  hardware.intel = {
    includes = [
      hardware.firmware
      hardware.intel.graphics
    ];

    graphics.nixos = {
      host,
      lib,
      pkgs,
      ...
    }: {
      nixpkgs = {
        hostPlatform = lib.mkDefault "x86_64-linux";
        config.packageOverrides = pkgs: {
          intel-vaapi-driver = pkgs.intel-vaapi-driver.override {enableHybridCodec = true;};
        };
      };

      environment = {
        systemPackages = [pkgs.intel-gpu-tools];
        sessionVariables.LIBVA_DRIVER_NAME = host.graphics.driver;
      };

      hardware.graphics = {
        enable = true;

        extraPackages = with pkgs; [
          intel-media-driver # LIBVA_DRIVER_NAME=iHD (for HD Graphics starting Broadwell (2014) and newer)
          # intel-media-sdk  # For Older GPU's
          intel-vaapi-driver # LIBVA_DRIVER_NAME=i965 (older but works better for Firefox/Chromium)
          intel-compute-runtime-legacy1 # OpenCL
          libvdpau-va-gl
          vpl-gpu-rt # for newer GPU's
        ];
      };
    };

    throttled.nixos = {
      # Throttling fix for Intel CPU's
      services.throttled = {
        enable = true;

        extraConfig = ''
          [GENERAL]
          Enabled: True
          Sysfs_Power_Path: /sys/class/power_supply/AC*/online
          Autoreload: True

          [BATTERY]
          # Update the registers every this many seconds
          Update_Rate_s: 30
          # Max package power for time window #1
          PL1_Tdp_W: 29
          # Time window #1 duration
          PL1_Duration_s: 28
          # Max package power for time window #2
          PL2_Tdp_W: 44
          # Time window #2 duration
          PL2_Duration_S: 0.002
          # Max allowed temperature before throttling
          Trip_Temp_C: 85
          # Set cTDP to normal=0, down=1 or up=2 (EXPERIMENTAL)
          cTDP: 2
          # Disable BDPROCHOT (EXPERIMENTAL)
          Disable_BDPROCHOT: True

          [AC]
          # Update the registers every this many seconds
          Update_Rate_s: 5
          # Max package power for time window #1
          PL1_Tdp_W: 44
          # Time window #1 duration
          PL1_Duration_s: 28
          # Max package power for time window #2
          PL2_Tdp_W: 44
          # Time window #2 duration
          PL2_Duration_S: 0.002
          # Max allowed temperature before throttling
          Trip_Temp_C: 95
          # Set HWP energy performance hints to 'performance' on high load (EXPERIMENTAL)
          # Uncomment only if you really want to use it
          HWP_Mode: True
          # Set cTDP to normal=0, down=1 or up=2 (EXPERIMENTAL)
          cTDP: 2
          # Disable BDPROCHOT (EXPERIMENTAL)
          Disable_BDPROCHOT: True

          # All voltage values are expressed in mV and *MUST* be negative (i.e. undervolt)!
          [UNDERVOLT.BATTERY]
          # CPU core voltage offset (mV)
          CORE: 0
          # Integrated GPU voltage offset (mV)
          GPU: 0
          # CPU cache voltage offset (mV)
          CACHE: 0
          # System Agent voltage offset (mV)
          UNCORE: 0
          # Analog I/O voltage offset (mV)
          ANALOGIO: 0

          # All voltage values are expressed in mV and *MUST* be negative (i.e. undervolt)!
          [UNDERVOLT.AC]
          # CPU core voltage offset (mV)
          CORE: 0
          # Integrated GPU voltage offset (mV)
          GPU: 0
          # CPU cache voltage offset (mV)
          CACHE: 0
          # System Agent voltage offset (mV)
          UNCORE: 0
          # Analog I/O voltage offset (mV)
          ANALOGIO: 0

          # [ICCMAX.AC]
          # # CPU core max current (A)
          # CORE:
          # # Integrated GPU max current (A)
          # GPU:
          # # CPU cache max current (A)
          # CACHE:

          # [ICCMAX.BATTERY]
          # # CPU core max current (A)
          # CORE:
          # # Integrated GPU max current (A)
          # GPU:
          # # CPU cache max current (A)
          # CACHE:
        '';
      };
    };

    nixos = {
      config,
      lib,
      ...
    }: {
      boot.kernelModules = [
        "msr"
        "kvm-intel"
      ];

      hardware.cpu.intel.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
    };
  };
}
