# Settings that apply ONLY when a host is built as a test VM
# (`...config.system.build.vm`). A normal build of the same host ignores
# everything inside `virtualisation.vmVariant`, so this file is safe to
# import on real machines.
{ lib, ... }:

{
  virtualisation.vmVariant = {
    virtualisation.memorySize = 8192; # MiB
    virtualisation.cores = 8;
    virtualisation.diskSize = 20480; # MiB; Steam etc. need room

    # A throwaway login for testing. Real machines never see it.
    users.users.rmovs.initialPassword = "test";

    # The VM boots its kernel directly, without Limine, so the kernel
    # variants can't be picked there anyway: skip building them.
    specialisation = lib.mkForce { };
    # The VM defines its own filesystems FROM this setting, while
    # modules/system/kernel.nix picks it by looking at the filesystems: a loop
    # (infinite recursion). Fix it here; mkVMOverride beats the default.
    boot.loader.efi.efiSysMountPoint = lib.mkVMOverride "/boot";

    # Mount this repo (on the host) inside the VM, so the dotfiles that are
    # linked live from the repo work there too. Editing them in the VM edits
    # the repo on the host: git shows (and can revert) every change.
    #
    # Shared with 9p rather than NixOS's default (virtiofs): virtiofs runs
    # unprivileged here and can't create files as my user, so the folder was
    # effectively read-only. With 9p's security_model=none, files are written
    # by QEMU as my host user, and appear as my user (uid 1000) in the VM.
    virtualisation.qemu.options = [
      "-virtfs local,path=$HOME/Projects/NixConfig,mount_tag=nixconfig,security_model=none"
    ];
    virtualisation.fileSystems."/mnt/nixconfig" = {
      device = "nixconfig";
      fsType = "9p";
      options = [ "trans=virtio" "version=9p2000.L" "msize=1048576" "cache=loose" "nofail" ];
    };
    boot.kernelModules = [ "9p" "9pnet_virtio" ];
    home-manager.users.rmovs.my.dotfiles.repo = "/mnt/nixconfig";
  };
}
