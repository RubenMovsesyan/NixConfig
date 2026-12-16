# Bluetooth, printers, scanners, firmware updates, controllers, keyboards.
{ pkgs, ... }:

{
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
  };

  # Printing (CUPS), plus discovery of network printers and scanners (Avahi).
  services.printing.enable = true;
  services.avahi = {
    enable = true;
    nssmdns4 = true;
    openFirewall = true;
  };

  # Scanners, including driverless network scanners (sane-airscan).
  hardware.sane = {
    enable = true;
    extraBackends = [ pkgs.sane-airscan ];
  };
  users.users.rmovs.extraGroups = [ "scanner" "lp" ];

  # Firmware updates for BIOS/UEFI and devices: `fwupdmgr update`.
  services.fwupd.enable = true;

  # Device rules for Steam controllers and many other game controllers.
  hardware.steam-hardware.enable = true;

  # QMK/VIA keyboard configurators may talk to the keyboard.
  hardware.keyboard.qmk.enable = true;
}
