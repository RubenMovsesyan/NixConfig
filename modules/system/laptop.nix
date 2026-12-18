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
    # This is only the fallback: while the desktop runs, Quickshell takes
    # over the lid (logind's "handle-lid-switch" inhibitor) and does what
    # the display popup says (home/config/quickshell/display/Display.qml).
    services.logind.settings.Login.HandleLidSwitch = "suspend";

    # "Suspend, then hibernate" (a lid choice): after 2 hours asleep the
    # machine wakes up briefly and hibernates, so a closed laptop stops
    # using battery. Needs a swap partition to resume from (hardware.nix).
    systemd.sleep.settings.Sleep.HibernateDelaySec = "2h";

    environment.systemPackages = [ pkgs.brightnessctl ];

    # Charge limit: a one-shot service at boot that writes the limit into
    # every battery that supports it. On a desktop there are no matching
    # files, so it does nothing. The limit chosen in the bar's power popup
    # wins: Quickshell saves it in /var/lib/battery-charge-limit/limit.
    systemd.services.battery-charge-limit = lib.mkIf (cfg.chargeLimit != null) {
      description = "Set battery charge limit";
      wantedBy = [ "multi-user.target" ];
      serviceConfig.Type = "oneshot";
      script = ''
        limit=${toString cfg.chargeLimit}
        saved=/var/lib/battery-charge-limit/limit
        [ -s $saved ] && limit=$(cat $saved)
        for f in /sys/class/power_supply/BAT*/charge_control_end_threshold; do
          [ -e "$f" ] && echo $limit > "$f" || true
        done
      '';
    };

    # Let the power popup change the limit without a password: the limit
    # files (in /sys, recreated every boot) become writable by the wheel
    # group (admins) whenever a battery appears. udev runs RUN+= programs
    # for each matching device; %p is its path under /sys.
    services.udev.extraRules =
      let
        allow = pkgs.writeShellScript "battery-limit-writable" ''
          for f in "$1"/charge_control_start_threshold "$1"/charge_control_end_threshold; do
            [ -e "$f" ] && ${pkgs.coreutils}/bin/chgrp wheel "$f" && ${pkgs.coreutils}/bin/chmod g+w "$f"
          done
          exit 0
        '';
      in
      ''
        SUBSYSTEM=="power_supply", KERNEL=="BAT*", RUN+="${allow} /sys%p"
      '';

    # Where the popup saves its choice (writable by wheel). systemd-tmpfiles
    # creates it at boot: d = directory, mode, owner, group.
    systemd.tmpfiles.rules = [ "d /var/lib/battery-charge-limit 0775 root wheel -" ];
  };
}
