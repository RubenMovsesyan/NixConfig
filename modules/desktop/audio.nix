# Sound: PipeWire, which also serves apps written for PulseAudio, ALSA and
# JACK. Bluetooth audio works through it automatically (Bluetooth is on in
# modules/system/peripherals.nix). Low-latency tuning for music production:
# later.
{ ... }:

{
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true; # for 32-bit games
    pulse.enable = true;
    jack.enable = true;
  };

  # Lets PipeWire run with realtime priority (fewer crackles).
  security.rtkit.enable = true;
}
