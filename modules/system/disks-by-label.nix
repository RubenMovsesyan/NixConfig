# Disks for machines WITHOUT an installer-generated
# machines/<host>/hardware-configuration.nix (the VM, and installs done from
# the minimal ISO by hand). flake.nix uses exactly one of the two.
#
# The convention (the same one the NixOS manual uses):
#   root partition:  ext4,  label "nixos"                (mkfs.ext4 -L nixos ...)
#   EFI partition:   FAT32, label "boot", at least 2 GB   (mkfs.fat -F 32 -n boot ...)
{ ... }:

{
  fileSystems."/" = {
    device = "/dev/disk/by-label/nixos";
    fsType = "ext4";
  };
  fileSystems."/boot" = {
    device = "/dev/disk/by-label/boot";
    fsType = "vfat";
    options = [ "fmask=0077" "dmask=0077" ]; # only root may read /boot
  };
}
