# Generic hardware support, so the same config runs on any x86_64 UEFI
# machine. Disks are NOT here: flake.nix's mkHost picks, per machine, either
# the installer's hardware-configuration.nix (in the machine's /etc/nixos)
# or the label convention in modules/system/disks-by-label.nix. It also
# hands NixOS the machine's hardware report (facter.json), if it has one.
#
# `modulesPath` is the folder of NixOS's own modules, passed in by NixOS.
{ config, lib, pkgs, modulesPath, ... }:

let
  # The report's graphics cards (none without a report). Intel's PCI vendor
  # id is 0x8086 (= 32902); NVIDIA's is handled in nvidia.nix.
  cards = config.hardware.facter.report.hardware.graphics_card or [ ];
  hasIntelGpu = builtins.any (card: (card.vendor.value or 0) == 32902) cards;
in
{
  imports = [
    # The kernel modules the NixOS installer itself uses to boot on unknown
    # hardware: disk controllers (NVMe, SATA, USB), VMs, and so on.
    (modulesPath + "/profiles/all-hardware.nix")
  ];

  # With a report (hardware.facter.reportPath, set by mkHost), NixOS
  # configures what it finds (exact drivers, Bluetooth, fingerprint reader,
  # CPU, ...); our own modules read it too (modules/system/nvidia.nix).
  # Without one, the generic set above still boots.

  # xhci_pci_prom21 is the USB driver for AMD 800-series chipsets
  # (Promontory 21), split out of xhci_pci in Linux 7.2. An installer
  # running 7.2 or newer writes it into hardware-configuration.nix, but
  # older kernels (the 6.18 LTS) don't have it, and a module missing from
  # the kernel fails the initrd build ("modules-shrunk"). There, xhci_pci
  # drives those controllers itself, so leave it out of the initrd.
  # availableKernelModules is a set of names (a list is turned into
  # { name = true; }), so one name can be switched off; mkForce wins over
  # the installer's `true`. Each kernel specialisation is evaluated with
  # its own kernel, so latest and zen (7.2+) still get the module.
  boot.initrd.availableKernelModules.xhci_pci_prom21 =
    lib.mkIf (lib.versionOlder config.boot.kernelPackages.kernel.version "7.2") (lib.mkForce false);

  # Swap in compressed RAM (on top of any swap partition the installer made).
  zramSwap.enable = true;

  # Hibernate: the memory is saved to the swap partition (not zram, which is
  # in memory itself), and at boot the kernel looks there to resume. Without
  # this setting it wouldn't know where to look, and a hibernated machine
  # would just boot fresh. The partition comes from the installer's
  # hardware-configuration.nix (swapDevices); with none, nothing is set.
  # `lib.findFirst cond default list`: the first element matching cond.
  boot.resumeDevice =
    let swap = lib.findFirst (d: d.randomEncryption.enable == false) null config.swapDevices;
    in lib.mkIf (swap != null) swap.device;

  # Weekly SSD trim.
  services.fstrim.enable = true;

  # GPU acceleration (OpenGL/Vulkan, video decoding) for whatever GPU is there.
  hardware.graphics.enable = true;
  # Intel GPUs encode and decode video through their own VA-API driver
  # (Mesa's drivers cover AMD only): screen recording (gpu-screen-recorder)
  # and hardware video playback need it. intel-media-driver ("iHD") covers
  # 5th-generation Core (Broadwell) and newer. Detected from the report.
  hardware.graphics.extraPackages = lib.optionals hasIntelGpu [ pkgs.intel-media-driver ];

  # Firmware blobs for Wi-Fi, Bluetooth, GPUs, ... and CPU microcode updates
  # for both vendors (only the one matching the CPU is loaded).
  hardware.enableRedistributableFirmware = true;
  hardware.cpu.intel.updateMicrocode = true;
  hardware.cpu.amd.updateMicrocode = true;
}
