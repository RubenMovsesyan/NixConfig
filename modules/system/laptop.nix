# Laptop features. On every machine, but they only act where there is a
# battery, so nothing needs detecting at build time:
#   - the charge-limit service skips machines without a battery
#   - lid settings do nothing on a machine without a lid
#   - power profiles and brightness control are useful (or harmless) anywhere
{ config, lib, pkgs, ... }:

let
  cfg = config.my.laptop;
in
{
  options.my.laptop.chargeLimit = lib.mkOption {
    # ints.between: a whole number in this range, checked at build time.
    type = lib.types.nullOr (lib.types.ints.between 50 100);
    default = 80;
    description = ''
      Stop charging the battery at this percentage, to make it last longer.
      null = no limit. Only works on laptops whose firmware supports it.
    '';
  };

  config = {
    # Power profiles (performance / balanced / power saver), also used by the
    # desktop UI later. Battery status for the bar.
    services.power-profiles-daemon.enable = true;
    services.upower.enable = true;

    # Closing the lid suspends (also the NixOS default, written out here).
    services.logind.settings.Login.HandleLidSwitch = "suspend";

    environment.systemPackages = [ pkgs.brightnessctl ];

    # Charge limit: a one-shot service at boot that writes the limit into
    # every battery that supports it. On a desktop there are no matching
    # files, so it does nothing.
    systemd.services.battery-charge-limit = lib.mkIf (cfg.chargeLimit != null) {
      description = "Set battery charge limit to ${toString cfg.chargeLimit}%";
      wantedBy = [ "multi-user.target" ];
      serviceConfig.Type = "oneshot";
      script = ''
        for f in /sys/class/power_supply/BAT*/charge_control_end_threshold; do
          [ -e "$f" ] && echo ${toString cfg.chargeLimit} > "$f" || true
        done
      '';
    };
  };
}
