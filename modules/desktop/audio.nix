# Sound: PipeWire, which also serves apps written for PulseAudio and ALSA.
# JACK apps run through the `pw-jack` wrapper: `pw-jack <app>`. (The old
# services.pipewire.jack.enable put PipeWire's JACK library in front of
# every program via LD_LIBRARY_PATH; the wrapper does it only for the app
# it starts.) Bluetooth audio works through it automatically (Bluetooth is on in
# modules/system/peripherals.nix). Low-latency tuning for music production:
# later.
{ pkgs, ... }:

{
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true; # for 32-bit games
    pulse.enable = true;
  };

  # pw-jack: run a JACK app on PipeWire. `pipewire.jack` is the package's
  # "jack" output (a package can have several outputs: bin, dev, man...).
  environment.systemPackages = [ pkgs.pipewire.jack ];

  # Lets PipeWire run with realtime priority (fewer crackles).
  security.rtkit.enable = true;
}
