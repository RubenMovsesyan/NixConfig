# Settings that apply ONLY when a host is built as a test VM
# (`...config.system.build.vm`). A normal build of the same host ignores
# everything inside `virtualisation.vmVariant`, so this file is safe to
# import on real machines.
{ ... }:

{
  virtualisation.vmVariant = {
    virtualisation.memorySize = 4096; # MiB
    virtualisation.cores = 4;

    # A throwaway login for testing. Real machines never see it.
    users.users.rmovs.initialPassword = "test";
  };
}
