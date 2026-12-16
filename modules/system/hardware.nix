# Generic hardware support, so the same config boots on any x86_64 UEFI
# machine without a hand-written hardware-configuration.nix.
#
# It relies on ONE install-time convention (the same one the NixOS manual uses):
#   root partition:  ext4,  label "nixos"   (mkfs.ext4 -L nixos ...)
#   EFI partition:   FAT32, label "boot", at least 2 GB  (mkfs.fat -F 32 -n boot ...)
#
# `modulesPath` is the folder of NixOS's own modules, passed in by NixOS.
{ config, lib, modulesPath, ... }:

let
  # This machine's hardware report, generated at install time by
  # `nixos-facter` (see facter/README.md). `+` joins a path and a string.
  report = ../../facter + "/${config.networking.hostName}.json";
in
{
  imports = [
    # The kernel modules the NixOS installer itself uses to boot on unknown
    # hardware: disk controllers (NVMe, SATA, USB), VMs, and so on.
    (modulesPath + "/profiles/all-hardware.nix")
  ];

  # If the report exists, NixOS reads it and configures what it finds (exact
  # drivers, Bluetooth, fingerprint reader, CPU, ...); our own modules read it
  # too (modules/system/nvidia.nix). Without a report, the generic set above
  # still boots. lib.mkIf: only set this option when the condition is true.
  hardware.facter.reportPath = lib.mkIf (builtins.pathExists report) report;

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

  # Weekly SSD trim.
  services.fstrim.enable = true;

  # GPU acceleration (OpenGL/Vulkan, video decoding) for whatever GPU is there.
  hardware.graphics.enable = true;

  # Firmware blobs for Wi-Fi, Bluetooth, GPUs, ... and CPU microcode updates
  # for both vendors (only the one matching the CPU is loaded).
  hardware.enableRedistributableFirmware = true;
  hardware.cpu.intel.updateMicrocode = true;
  hardware.cpu.amd.updateMicrocode = true;
}
