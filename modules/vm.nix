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

    # Mount this repo (on the host) inside the VM, so the dotfiles that are
    # linked live from the repo work there too. Editing them in the VM edits
    # the repo on the host: git shows (and can revert) every change.
    virtualisation.sharedDirectories.nixconfig = {
      source = "$HOME/Projects/NixConfig"; # host path, expanded on the host
      target = "/mnt/nixconfig";
    };
    home-manager.users.rmovs.my.dotfiles.repo = "/mnt/nixconfig";
  };
}
