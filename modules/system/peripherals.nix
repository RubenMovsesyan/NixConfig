# Bluetooth, printers, scanners, firmware updates, controllers, keyboards.
{ config, pkgs, ... }:

{
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
    # Written to /etc/bluetooth/main.conf. Experimental: lets headphones
    # report their battery level (shown by the bar's Bluetooth widget).
    settings.General.Experimental = true;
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
  users.users.${config.my.user.name}.extraGroups = [ "scanner" "lp" ];

  # Firmware updates for BIOS/UEFI and devices: `fwupdmgr update`.
  services.fwupd.enable = true;

  # Device rules for Steam controllers and many other game controllers.
  hardware.steam-hardware.enable = true;

  # QMK/VIA keyboard configurators may talk to the keyboard.
  hardware.keyboard.qmk.enable = true;
}
