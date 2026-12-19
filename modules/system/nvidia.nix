# NVIDIA driver, switched on automatically when the machine's hardware report
# (facter.json, in the machine's /etc/nixos) contains an NVIDIA GPU. No per-machine setting.
{ config, lib, pkgs, ... }:

let
  # The report's graphics cards, or an empty list if there is no report.
  # `a.b or x` means: a.b if it exists, otherwise x.
  cards = config.hardware.facter.report.hardware.graphics_card or [ ];

  # NVIDIA's PCI vendor id is 0x10de (= 4318).
  isNvidia = card: (card.vendor.value or 0) == 4318;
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
