# NVIDIA driver, switched on automatically when the machine's hardware report
# (facter.json, in the machine's /etc/nixos) contains an NVIDIA GPU. No per-machine setting.
{ config, lib, pkgs, ... }:

let
  # The report's graphics cards, or an empty list if there is no report.
  # `a.b or x` means: a.b if it exists, otherwise x.
  cards = config.hardware.facter.report.hardware.graphics_card or [ ];

  # NVIDIA's PCI vendor id is 0x10de (= 4318).
  isNvidia = card: (card.vendor.value or 0) == 4318;

  # Is a screen plugged into an NVIDIA card? The report lists each monitor
  # with `attached_to`: the `index` of the card it hangs off. A desktop
  # with its screens on the NVIDIA card: yes. A laptop whose built-in
  # screen is wired to the CPU's graphics (NVIDIA only for rendering): no.
  # map: apply a function to every element of a list.
  nvidiaIndexes = map (card: card.index or null) (builtins.filter isNvidia cards);
  monitors = config.hardware.facter.report.hardware.monitor or [ ];
  screenOnNvidia = builtins.any
    (m: builtins.elem (m.attached_to or null) nvidiaIndexes) monitors;
in
{
  options.my.nvidia.enable = lib.mkOption {
    type = lib.types.bool;
    # builtins.any: true if the test holds for at least one list element.
    default = builtins.any isNvidia cards;
    description = "Use the NVIDIA driver. Detected from the hardware report.";
  };

  config = lib.mkIf config.my.nvidia.enable {
    services.xserver.videoDrivers = [ "nvidia" ];

    hardware.nvidia = {
      # Open kernel modules: recommended for RTX 20xx (Turing) and newer.
      open = true;
      modesetting.enable = true; # required for Wayland
      # The driver is built for whichever kernel is running, so it follows
      # the kernel choice (and each kernel specialisation) automatically.
      package = config.boot.kernelPackages.nvidiaPackages.stable;
      # Save the card's memory over suspend and restore it on waking:
      # without it, a Wayland desktop can wake up with garbled or black
      # windows.
      powerManagement.enable = true;
    };

    # The boot splash (Plymouth, modules/desktop/startup.nix) on the NVIDIA
    # card's screens. The NVIDIA driver loads late (after the initrd, the
    # small first-stage system), so until then the only picture on those
    # screens is the plain framebuffer the firmware left behind (simpledrm).
    # Plymouth ignores simpledrm by default and waits for a "real" graphics
    # driver; on a desktop with graphics in the CPU too, the first real one
    # is that chip's (loaded in the initrd), which has no screen, so the
    # splash was drawn where nobody sees it. This lets Plymouth draw on
    # simpledrm from the start; when the NVIDIA driver takes the screen
    # over, Plymouth moves to it. Only where a screen is on the NVIDIA card
    # (screenOnNvidia, above): a laptop's splash, on its built-in screen's
    # chip, stays as it was.
    #
    # (The other way, loading the driver in the initrd, adds ~70 MB of GPU
    # firmware to every initrd: three kernels a generation don't fit the
    # 1 GB /boot for long.)
    # lib.optional: a one-element list if the condition holds, else [ ].
    boot.kernelParams = lib.optional screenOnNvidia "plymouth.use-simpledrm";

    # Video decoding on the card (VA-API, which browsers and players use).
    # The settings that pick it (LIBVA_DRIVER_NAME etc.) are set at login,
    # only when the NVIDIA card is the one drawing the screens
    # (modules/desktop/startup.nix, gpuEnv).
    hardware.graphics.extraPackages = [ pkgs.nvidia-vaapi-driver ];

    # The NixOS CUDA team's binary cache: CUDA-enabled apps (e.g. Blender with
    # CUDA) download from here instead of compiling locally. Checked
    # 2026-12-15 against wiki.nixos.org/wiki/CUDA.
    nix.settings.extra-substituters = [ "https://cache.nixos-cuda.org" ];
    nix.settings.extra-trusted-public-keys = [
      "cache.nixos-cuda.org:74DUi4Ye579gUqzH4ziL9IyiJBlDpMRn9MBN8oNan9M="
    ];
  };
}
