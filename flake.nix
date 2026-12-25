# flake.nix: the entry point of the repo.
#
# The whole file is ONE Nix expression: an attribute set (the { ... }),
# Nix's version of a JSON object / dictionary.
{
  # A string. Shown by `nix flake show`.
  description = "Ruben's NixOS configurations";

  # inputs: the external things this repo depends on. The exact commit of
  # each gets recorded in flake.lock, so every build uses the same versions
  # until you run `nix flake update` on purpose.
  inputs = {
    # The stable base: everything comes from here unless said otherwise.
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

    # Rolling release, for the few packages listed in
    # modules/packages/unstable.nix.
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";

    # Dotfiles and user programs (see home/). Same release as nixpkgs.
    home-manager.url = "github:nix-community/home-manager/release-26.11";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";

    # Encrypted secrets stored in this repo (modules/system/security.nix).
    sops-nix.url = "github:Mic92/sops-nix";
    sops-nix.inputs.nixpkgs.follows = "nixpkgs";

    # ---- Projects' own flakes, used in modules/packages/flake-packages.nix --
    # `follows = "nixpkgs"` makes a flake reuse our nixpkgs instead of
    # downloading its own. But a flake's binary cache was built with ITS
    # nixpkgs, so following ours means cache misses and local compiling.
    # Rule: follow ours, unless the flake has a binary cache.

    # Stylix: one theme (colours, wallpaper, fonts, cursor) applied to every
    # app it knows (modules/desktop/theme.nix, themes/). Its release branch
    # matches our NixOS release, so it can follow our nixpkgs.
    stylix.url = "github:nix-community/stylix/release-26.11";
    stylix.inputs.nixpkgs.follows = "nixpkgs";

    # Zen browser (not in nixpkgs). Repackages Zen's release binaries.
    zen-browser.url = "github:0xc000022070/zen-browser-flake";
    zen-browser.inputs.nixpkgs.follows = "nixpkgs";
    # Its Home Manager module (home/zen.nix) is built on Home Manager's
    # Firefox module: use our Home Manager for it, not a second copy.
    zen-browser.inputs.home-manager.follows = "home-manager";

    # Claude Code, checked for new releases hourly. Has a binary cache.
    claude-code.url = "github:sadjow/claude-code-nix";

    # Many AI coding tools; we use its codex. Has a binary cache.
    llm-agents.url = "github:numtide/llm-agents.nix";

    # herdr, from the project itself. Compiles locally (Rust, small).
    herdr.url = "github:herdrdev/herdr";
    herdr.inputs.nixpkgs.follows = "nixpkgs";
    # herdr gets its Rust compiler from rust-overlay. Its pinned copy uses
    # `stdenv.isLinux`, which our nixpkgs warns about on every build; a newer
    # rust-overlay fixed that. `follows` swaps the input herdr asked for with
    # ours, the same way as nixpkgs above. (Remove once herdr updates its
    # own lock: `nix flake metadata github:herdrdev/herdr`.)
    rust-overlay.url = "github:oxalica/rust-overlay";
    rust-overlay.inputs.nixpkgs.follows = "nixpkgs";
    herdr.inputs.rust-overlay.follows = "rust-overlay";

    # The machine being built: its own files (hardware, hardware report,
    # settings), which stay on it, in /etc/nixos, not in this repo. Here it
    # points at machine/, an empty stand-in; builds replace it with the real
    # folder: `--override-input machine path:/etc/nixos` (home/bin/rebuild,
    # deploy.sh, bootstrap.sh do that). `flake = false`: a plain folder of
    # files, not a flake. "path:./machine" is relative to this repo.
    machine.url = "path:./machine";
    machine.flake = false;
  };

  # Binary caches to use when BUILDING this flake from a machine that isn't
  # set up with them yet (e.g. the NixOS installer): Nix asks once whether to
  # trust them (or pass --accept-flake-config). Only admins ("trusted users")
  # are asked; installed machines get the caches from
  # modules/packages/flake-packages.nix and modules/system/nvidia.nix.
  nixConfig = {
    extra-substituters = [
      "https://claude-code.cachix.org"
      "https://cache.numtide.com"
      "https://cache.nixos-cuda.org"
    ];
    extra-trusted-public-keys = [
      "claude-code.cachix.org-1:YeXf2aNu7UTX8Vwrze0za1WEDS+4DuI2kVeWEE4fsRk="
      "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
      "cache.nixos-cuda.org:74DUi4Ye579gUqzH4ziL9IyiJBlDpMRn9MBN8oNan9M="
    ];
  };

  # outputs is a FUNCTION. `{ self, nixpkgs, ... }:` means: "take one
  # argument, an attribute set, and pull the attributes `self` and `nixpkgs`
  # out of it; `...` means ignore any others". `inputs@` additionally names
  # the WHOLE argument `inputs`. Everything after the colon is the
  # function's body, i.e. what it returns.
  outputs = inputs@{ self, nixpkgs, ... }:
    # let ... in: define local names, usable in the expression after `in`.
    let
      lib = nixpkgs.lib;

      # mkHost builds one machine. Every machine gets the same modules; what
      # differs comes from its own folder (`machine`: /etc/nixos on the
      # machine, null for the VM), which may hold:
      #   hardware-configuration.nix  the installer's: which disks to mount.
      #                               Without it, disks are found by label.
      #   facter.json                 hardware report (nixos-facter): exact
      #                               drivers, NVIDIA, Bluetooth, ...
      #   settings.nix                its own choices: hostname, `my.*`
      #                               (bootstrap.sh writes it), e.g.
      #     { networking.hostName = "rmlaptop"; my.kernel.default = "zen"; }
      #   local/*.nix                 the user's own settings for this
      #   local/home/*.nix            machine: system, and Home Manager for
      #                               the main user. Every .nix file there
      #                               counts (modules/system/machine-local.nix)
      # A module can be a file holding just an attribute set like that.

      # A file of the machine's folder: its path in a list if the machine
      # has it, else [ ]. lib.optional: [ x ] if the condition holds, else [ ].
      machineFile = machine: name: lib.optional
        (machine != null && builtins.pathExists (machine + "/${name}"))
        (machine + "/${name}");

      # Every .nix file in one of the machine's folders, sorted by name,
      # or [ ] if there's no such folder. builtins.readDir gives
      # { "<name>" = "regular" | "directory" | ...; }; lib.filterAttrs
      # keeps the regular files ending in .nix (not hidden ones, like an
      # editor's temporary files).
      machineNixFiles = machine: dir:
        let path = machine + "/${dir}"; in
        if machine == null || !builtins.pathExists path then [ ]
        else map (name: path + "/${name}") (lib.sort lib.lessThan (lib.attrNames
          (lib.filterAttrs
            (name: kind: kind == "regular" && lib.hasSuffix ".nix" name && !lib.hasPrefix "." name)
            (builtins.readDir path))));
      mkHost = { hostName ? null, machine ? null }:
        let
          file = machineFile machine;
          installerHardware = file "hardware-configuration.nix";
          localSystem = machineNixFiles machine "local";
          localHome = machineNixFiles machine "local/home";
        in
        lib.nixosSystem {
          system = "x86_64-linux";
          # Extra arguments handed to every module, next to pkgs, config, lib.
          # `inherit inputs;` is short for `inputs = inputs;`.
          specialArgs = { inherit inputs; };
          # A path to a folder means its default.nix: ./modules/default.nix
          # lists every module. `++` joins two lists.
          modules = [ ./modules ]
            ++ (if installerHardware != [ ] then installerHardware
                else [ ./modules/system/disks-by-label.nix ])
            # map: one module per report (zero or one), telling NixOS's
            # facter support where it is.
            ++ map (report: { hardware.facter.reportPath = report; }) (file "facter.json")
            ++ file "settings.nix"
            # The user's own files: system ones are modules like any other;
            # home ones join the main user's Home Manager configuration.
            ++ localSystem
            ++ [
              ({ config, ... }: {
                home-manager.users.${config.my.user.name}.imports = localHome;
                # Their names, for the generated this-machine skill.
                my.machineLocal.files = map baseNameOf localSystem
                  ++ map (f: "home/" + baseNameOf f) localHome;
              })
            ]
            ++ lib.optional (hostName != null) { networking.hostName = hostName; };
        };

      # Home Manager on its own, without NixOS: the Mac (NOTES.md, "macOS")
      # and other Linux distros (NOTES.md, "Other Linux distros"). Nix
      # manages my dotfiles, the tools they configure and project
      # environments; the machine's own system (macOS, Ubuntu, ...) stays as
      # it is. Its own folder (`machine`: ~/.config/nixconfig-machine, owned
      # by me, so no sudo) may hold:
      #   settings.nix         my.user.name, my.user.fullName, my.git.email,
      #                        my.theme, my.desktop.enable (home/my.nix):
      #                        a Home Manager module
      #   local/home/*.nix     the machine's own Home Manager settings
      # `modules`: what this kind of machine adds to home/ (home/darwin.nix,
      # home/generic-linux.nix).
      mkHome = { machine ? null, system, modules }:
        let localHome = machineNixFiles machine "local/home"; in
        inputs.home-manager.lib.homeManagerConfiguration {
          # On NixOS, Home Manager uses the system's pkgs; here we make our
          # own from the same nixpkgs, for the machine's platform.
          pkgs = import nixpkgs {
            inherit system;
            config.allowUnfree = true;
          };
          # `osConfig` is the NixOS configuration Home Manager is part of;
          # there is none here (home/agents.nix checks for null).
          extraSpecialArgs = { inherit inputs; osConfig = null; };
          modules = [ ./home ./home/standalone.nix ] ++ modules
            ++ machineFile machine "settings.nix"
            ++ localHome
            ++ [{ my.machineLocal.files = map (f: "home/" + baseNameOf f) localHome; }];
        };
      mkMac = { machine ? null, system ? "aarch64-darwin" }:
        mkHome { inherit machine system; modules = [ ./home/darwin.nix ]; };
      # Any other Linux distro (Ubuntu, ...): terminal environment, or
      # (later) the desktop too (my.desktop.enable).
      mkLinux = { machine ? null, system ? "x86_64-linux" }:
        mkHome { inherit machine system; modules = [ ./home/generic-linux.nix ]; };

      # The carry-in shell (home/carry.nix): my shell and tools, with a home
      # of their own, on any machine with Nix. Built from the same home
      # modules, with no machine folder; `nix run .#shell` starts it.
      carryShell = system: (mkHome {
        inherit system;
        modules = [ ./home/carry.nix ];
      }).config.my.carry.launcher;
    in
    {
      # The VM for testing (no machine files: disks by label, which the VM
      # replaces with its own anyway), and `machine`: whichever machine's
      # folder the build is given (see inputs.machine).
      nixosConfigurations = {
        vm = mkHost { hostName = "vm"; };
        machine = mkHost { machine = inputs.machine; };
      };

      # The Mac, built with its folder the same way as `machine`:
      #   home-manager switch --flake .#mac \
      #     --override-input machine path:$HOME/.config/nixconfig-machine
      # (home/bin/rebuild does that).
      homeConfigurations.mac = mkMac { machine = inputs.machine; };
      # Any other Linux distro (Ubuntu, ...), the same way, with its folder
      # in ~/.config/nixconfig-machine.
      homeConfigurations.linux = mkLinux { machine = inputs.machine; };

      # For anyone building their own machines from this config.
      lib = { inherit mkHost mkHome mkMac mkLinux; };

      # The carry-in shell as a package (`nix build .#shell`), and as an
      # app below.
      packages = lib.genAttrs [ "x86_64-linux" "aarch64-darwin" ] (system: {
        shell = carryShell system;
      });

      # Set up a freshly installed NixOS machine, no clone needed first:
      #   nix --extra-experimental-features 'nix-command flakes' \
      #     run --accept-flake-config github:RubenMovsesyan/NixConfig#bootstrap
      # It runs bootstrap.sh, which clones the repo and continues from there.
      # The same on a Mac or another Linux distro (Home Manager only).
      # lib.genAttrs: one entry per platform,
      # { x86_64-linux = f "x86_64-linux"; aarch64-darwin = ...; }.
      #
      # `shell`: the carry-in shell (home/carry.nix), on any machine with Nix:
      #   nix run github:RubenMovsesyan/NixConfig#shell
      apps = lib.genAttrs [ "x86_64-linux" "aarch64-darwin" ] (system:
        let pkgs = nixpkgs.legacyPackages.${system}; in {
          bootstrap = {
            type = "app";
            program = toString (pkgs.writeShellScript "bootstrap"
              ''exec ${pkgs.bash}/bin/bash ${./bootstrap.sh} "$@"'');
          };
          shell = {
            type = "app";
            program = "${carryShell system}/bin/nixconfig-shell";
          };
        });

      # `nix flake check` builds these too (next to every configuration):
      # here, that every agent skill's SKILL.md is well-formed
      # (agents/check-skills.sh says what it checks). runCommand: a build
      # step that succeeds only if the script does.
      checks.x86_64-linux.skills =
        let pkgs = nixpkgs.legacyPackages.x86_64-linux;
        in
        pkgs.runCommand "check-skills" { }
          ''
            ${pkgs.bash}/bin/bash ${./agents/check-skills.sh} ${./agents/skills} ${./agents/personal/skills} ${./.agents/skills}
            touch $out
          '';

      # Starting points for project environments:
      #   nix flake init -t $NIXCONFIG#cpp
      # writes flake.nix, .envrc and .gitignore into the current folder; then
      # `direnv allow`. Projects can also write their own flake.nix, or point
      # their .envrc at any other flake's devShell (`use flake <ref>#<name>`).
      templates = {
        cpp = { path = ./templates/cpp; description = "C++23 with clang"; };
        python = { path = ./templates/python; description = "Python with uv"; };
        rust = { path = ./templates/rust; description = "Rust (stable, nixpkgs)"; };
      };
    };
}
