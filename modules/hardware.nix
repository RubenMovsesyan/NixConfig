# Generic hardware support, so the same config boots on any x86_64 UEFI
# machine without a generated hardware-configuration.nix.
#
# It relies on ONE install-time convention (the same one the NixOS manual uses):
#   root partition:  ext4,  label "nixos"   (mkfs.ext4 -L nixos ...)
#   EFI partition:   FAT32, label "boot"    (mkfs.fat -F 32 -n boot ...)
#
# `modulesPath` is the folder of NixOS's own modules, passed in by NixOS.
{ modulesPath, ... }:

{
  imports = [
    # The kernel modules the NixOS installer itself uses to boot on unknown
    # hardware: disk controllers (NVMe, SATA, USB), VMs, and so on.
    # `+` joins a path and a string into a new path.
    (modulesPath + "/profiles/all-hardware.nix")
  ];

  fileSystems."/" = {
    device = "/dev/disk/by-label/nixos";
    fsType = "ext4";
  };
  fileSystems."/boot" = {
    device = "/dev/disk/by-label/boot";
    fsType = "vfat";
    options = [ "fmask=0077" "dmask=0077" ]; # only root may read /boot
  };

  # Swap in compressed RAM instead of a swap partition: nothing to set up per disk.
  zramSwap.enable = true;

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  # Firmware blobs for Wi-Fi, Bluetooth, GPUs, ... and CPU microcode updates
  # for both vendors (only the one matching the CPU is loaded).
  hardware.enableRedistributableFirmware = true;
  hardware.cpu.intel.updateMicrocode = true;
  hardware.cpu.amd.updateMicrocode = true;
}
