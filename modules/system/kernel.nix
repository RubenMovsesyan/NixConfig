# Kernels and boot loader.
#
# Every machine gets three kernels: LTS, latest and zen. One of them is the
# system's main kernel; the other two become *specialisations*: variants of
# the same system that differ only in the kernel. Limine shows every
# generation as a submenu: its main entry, then one entry per variant.
{ config, lib, pkgs, ... }:

let
  cfg = config.my.kernel;

  # The three kernels, by name. Each value is a whole "kernel package set":
  # the kernel plus out-of-tree modules built for it (like the NVIDIA driver).
  kernels = {
    lts = pkgs.linuxPackages;
    latest = pkgs.linuxPackages_latest;
    zen = pkgs.linuxPackages_zen;
  };
in
{
  # options: declares new settings that any module (or a machine in
  # flake.nix) can set. `config` (below) then uses their values.
  options.my.kernel.default = lib.mkOption {
    # enum: only these strings are allowed; a typo fails the build.
    type = lib.types.enum (builtins.attrNames kernels);
    default = "lts";
    description = "Which kernel boots by default. The others are boot entries too.";
  };

  config = {
    # /tmp is for things that needn't survive a boot (~/Scratch is for
    # things that should, for a while): empty it at every boot. It stays on
    # the disk (not tmpfs in RAM), so big files there don't use memory.
    boot.tmp.cleanOnBoot = true;

    boot.kernelPackages = kernels.${cfg.default};

    # One specialisation per OTHER kernel. lib.filterAttrs keeps the entries
    # whose name isn't the default; lib.mapAttrs turns each remaining kernel
    # into a specialisation that swaps it in. mkForce overrides the value
    # set above, which the specialisation inherits.
    specialisation = lib.mapAttrs
      (name: kernel: {
        configuration.boot.kernelPackages = lib.mkForce kernel;
      })
      (lib.filterAttrs (name: _: name != cfg.default) kernels);

    boot.loader.limine = {
      enable = true;
      efiSupport = true;
      # Keep /boot from filling up: a generation can hold three new kernels
      # (~70 MB each with initrd; unchanged ones are shared between
      # generations). 5 fits a 1 GB EFI partition, the graphical installer's
      # size. Older generations stay bootable via `nixos-rebuild --rollback`
      # until garbage collection.
      maxGenerations = 5;
      # Look, timeout and menu layout: to settle when we work on the UI.
    };
    boot.loader.efi.canTouchEfiVariables = true;
    # Where the EFI partition is mounted: /boot (current installers, the
    # label convention) or /boot/efi (some older/other installers).
    # lib.mkDefault: a fallback another module can replace (vm.nix does)
    # without this `if` ever being evaluated.
    boot.loader.efi.efiSysMountPoint = lib.mkDefault (
      if config.fileSystems ? "/boot/efi" then "/boot/efi" else "/boot"
    );
  };
}
