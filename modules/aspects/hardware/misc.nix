{inputs, ...}: {
  hardware = {
    firmware.nixos = {pkgs, ...}: {
      hardware.firmware = [pkgs.linux-firmware];
      services.fwupd.enable = true;
      preservation.preserveAt."/persist".directories = ["/var/lib/fwupd"];

      hardware = {
        ksm.enable = true;
        enableRedistributableFirmware = true;
      };
    };
  };
}
