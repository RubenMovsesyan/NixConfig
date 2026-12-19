# Settings that apply ONLY when a host is built as a test VM
# (`...config.system.build.vm`). A normal build of the same host ignores
# everything inside `virtualisation.vmVariant`, so this file is safe to
# import on real machines.
{ config, lib, pkgs, ... }:

let
  # BlueZ with its Bluetooth emulator (btvirt), for the simulated Bluetooth
  # below. overrideAttrs: the same package with some build settings changed.
  btvirt = pkgs.bluez.overrideAttrs (old: {
    pname = "bluez-btvirt";
    doCheck = false;
    doInstallCheck = false;
    configureFlags = old.configureFlags ++ [ "--enable-testing" ];
    postInstall = old.postInstall + "\ninstall -Dm755 emulator/btvirt $out/bin/btvirt\n";
  });
in

{
  virtualisation.vmVariant = {
    virtualisation.memorySize = 8192; # MiB
    virtualisation.cores = 8;
    virtualisation.diskSize = 20480; # MiB; Steam etc. need room
    # The boot splash (Plymouth) needs a screen early: real machines have
    # the firmware's (UEFI) framebuffer; the VM boots its kernel directly,
    # so load its graphics driver in the initrd.
    boot.initrd.kernelModules = [ "virtio_gpu" ];
    # The VM also has a serial console (vmctl's), on which Plymouth would
    # print boot text instead of drawing the splash.
    boot.kernelParams = [ "plymouth.ignore-serial-consoles" ];

    # A throwaway login for testing: user `user` (my.user.name's default),
    # password test. Real machines never see it.
    users.users.${config.my.user.name}.initialPassword = "test";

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
    #
    # Which folder: the host's checkout, $NIXCONFIG on a machine running this
    # config, else ~/Projects/NixConfig (a working copy on another distro).
    # The run script expands it when the VM starts; `\${` keeps Nix from
    # reading `${...}` as its own interpolation.
    virtualisation.qemu.options = [
      "-virtfs local,path=\${NIXCONFIG:-$HOME/Projects/NixConfig},mount_tag=nixconfig,security_model=none"
      # A sound card (speaker + mic) that plays into nothing, so the audio
      # widget has a real output and input to work with.
      "-audiodev none,id=snd0"
      "-device intel-hda"
      "-device hda-duplex,audiodev=snd0"
    ];
    virtualisation.fileSystems."/mnt/nixconfig" = {
      device = "nixconfig";
      fsType = "9p";
      options = [ "trans=virtio" "version=9p2000.L" "msize=1048576" "cache=loose" "nofail" ];
    };
    # 9p: the shared repo folder; mac80211_hwsim: simulated Wi-Fi (below).
    # test_power: a fake battery + charger (test_battery, test_ac) for the
    # power widget; change it in /sys/module/test_power/parameters/.
    boot.kernelModules = [ "9p" "9pnet_virtio" "mac80211_hwsim" "test_power" ];
    home-manager.users.${config.my.user.name}.my.dotfiles.repo = "/mnt/nixconfig";
    # Home Manager's activation at boot (a system service) links into the
    # repo: start it once the shared folder is mounted. The mount's unit is
    # named after its path (/mnt/nixconfig -> mnt-nixconfig.mount).
    systemd.services."home-manager-${config.my.user.name}" = {
      after = [ "mnt-nixconfig.mount" ];
      wants = [ "mnt-nixconfig.mount" ];
    };

    # Simulated Wi-Fi, to test the bar's network widget without hardware.
    # mac80211_hwsim creates fake radios that hear each other: wlan0 is the
    # VM's Wi-Fi card (NetworkManager uses it); wlan1 and wlan2 are access
    # points, moved into their own network namespace "aps" (a separate
    # network stack, like another device) and run by hostapd:
    #   "TestNet"  WPA2, password testpass123, no internet behind it
    #   "OpenCafe" open, a fake captive portal: its DNS answers every name
    #              with the access point, whose web server shows a "login
    #              page", whatever page is asked for
    boot.extraModprobeConfig = "options mac80211_hwsim radios=3";
    # NixOS's VM module turns Wi-Fi support (wpa_supplicant) off, since VMs
    # normally have no Wi-Fi, with mkVMOverride (priority 10). Priorities:
    # lower number wins, so 9 beats it. (mkForce is 50: not enough here.)
    networking.wireless.enable = lib.mkOverride 9 true;
    systemd.services.vm-test-access-points = {
      wantedBy = [ "multi-user.target" ];
      after = [ "sys-subsystem-net-devices-wlan2.device" ];
      wants = [ "sys-subsystem-net-devices-wlan2.device" ];
      path = with pkgs; [ hostapd dnsmasq iproute2 iw python3 ];
      script = ''
        ip netns add aps
        ip -n aps link set lo up
        for dev in wlan1 wlan2; do
          iw phy "$(cat /sys/class/net/$dev/phy80211/name)" set netns name aps
        done
        aps() { ip netns exec aps "$@"; }

        cat > /run/ap-testnet.conf <<EOF
        interface=wlan1
        driver=nl80211
        ssid=TestNet
        hw_mode=g
        channel=1
        wpa=2
        wpa_key_mgmt=WPA-PSK
        rsn_pairwise=CCMP
        wpa_passphrase=testpass123
        EOF
        cat > /run/ap-opencafe.conf <<EOF
        interface=wlan2
        driver=nl80211
        ssid=OpenCafe
        hw_mode=g
        channel=6
        EOF
        aps hostapd -B /run/ap-testnet.conf /run/ap-opencafe.conf
        aps ip addr add 10.42.1.1/24 dev wlan1
        aps ip addr add 10.42.2.1/24 dev wlan2

        # TestNet: addresses only (--port=0: no DNS)
        aps dnsmasq --keep-in-foreground --pid-file= --port=0 --bind-interfaces \
          --interface=wlan1 --dhcp-range=10.42.1.10,10.42.1.50,12h &
        # OpenCafe: addresses + DNS that sends every name to the portal
        aps dnsmasq --keep-in-foreground --pid-file= --bind-interfaces \
          --interface=wlan2 --no-resolv --address=/#/10.42.2.1 \
          --dhcp-range=10.42.2.10,10.42.2.50,12h &
        # The portal's "login page"
        aps python3 -c '
        import http.server
        class Portal(http.server.BaseHTTPRequestHandler):
            def do_GET(self):
                page = b"<h1>OpenCafe Wi-Fi</h1><p>Test captive portal (VM only).</p>"
                self.send_response(200)
                self.send_header("Content-Type", "text/html")
                self.send_header("Content-Length", str(len(page)))
                self.end_headers()
                self.wfile.write(page)
        http.server.HTTPServer(("10.42.2.1", 80), Portal).serve_forever()
        ' &
        wait
      '';
    };

    # Simulated Bluetooth, to test the bar's Bluetooth widget. BlueZ's
    # emulator (btvirt) creates virtual controllers that can see each other:
    # hci0 is the VM's own Bluetooth, hci1 and hci2 pretend to be devices
    # nearby ("Test Headset", "Test Mouse"). nixpkgs builds BlueZ
    # without its emulator, so this VM-only copy adds it (the system's BlueZ
    # stays as it is). No audio or battery: those need real devices.
    systemd.services.vm-test-bluetooth = {
      wantedBy = [ "multi-user.target" ];
      after = [ "bluetooth.service" ];
      path = [ btvirt pkgs.kmod ];
      script = ''
        modprobe hci_vhci
        btvirt -l3 &
        sleep 5
        # The two "devices": powered, visible, accepting pairing.
        btmgmt --index 1 power on
        btmgmt --index 1 name "Test Headset"
        # Device class: major, minor (minor is stored shifted 2 bits left)
        btmgmt --index 1 class 4 4        # audio/video: headset
        btmgmt --index 1 bondable on
        btmgmt --index 1 connectable on
        btmgmt --index 1 discov yes
        btmgmt --index 2 power on
        btmgmt --index 2 name "Test Mouse"
        btmgmt --index 2 class 5 128      # peripheral: mouse
        btmgmt --index 2 bondable on
        btmgmt --index 2 connectable on
        btmgmt --index 2 discov yes
        wait
      '';
    };

    # A second output, "Test Speakers" (it plays into nothing), to test
    # switching outputs and moving apps between them.
    services.pipewire.extraConfig.pipewire."91-vm-test-speakers" = {
      "context.objects" = [
        {
          factory = "adapter";
          args = {
            "factory.name" = "support.null-audio-sink";
            "node.name" = "vm-test-speakers";
            "node.description" = "Test Speakers";
            "media.class" = "Audio/Sink";
            "audio.position" = "FL,FR";
          };
        }
      ];
    };

    # A simulated fingerprint reader (libfprint's virtual device, the one
    # fprintd's own tests use), for the lock screen and the Fingerprints
    # dialog. fprintd listens on a socket for what the "finger" does:
    #   sudo fp-virtual SCAN finger1    touch with finger "finger1" (one
    #                                   touch per enroll step; a test matches
    #                                   when it's the same name as enrolled)
    #   sudo fp-virtual SCAN other      a finger that isn't enrolled
    #   sudo fp-virtual RETRY 0         "didn't catch that" (1 too short,
    #                                   2 not centered, 3 lift and retry)
    # It needs 5 touches to enroll. ProtectSystem=strict in fprintd's unit
    # makes /run read-only for it, so it gets its own folder there.
    systemd.services.fprintd.environment.FP_VIRTUAL_DEVICE = "/run/fprintd-virtual/sock";
    systemd.services.fprintd.serviceConfig.RuntimeDirectory = "fprintd-virtual";
    environment.systemPackages = [
      (pkgs.writeShellScriptBin "fp-virtual" ''
        printf '%s' "$*" | ${pkgs.socat}/bin/socat - UNIX-CONNECT:/run/fprintd-virtual/sock
      '')
      # Screen recording: the VM has no GPU for gpu-screen-recorder, so
      # home/bin/record falls back to wf-recorder (CPU encoding, no pause).
      pkgs.wf-recorder
    ];
  };
}
