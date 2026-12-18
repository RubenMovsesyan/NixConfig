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
      # mkHost builds one machine from its name. Every machine gets the same
      # modules; what differs comes from its folder, machines/<hostName>/.
      mkHost = hostName:
        let
          dir = ./machines + "/${hostName}";
          # The installer's hardware file, copied in after a normal install
          # (machines/README.md). It knows this machine's disks; without it,
          # the disks are found by label.
          installerHardware = dir + "/hardware-configuration.nix";
          disks =
            if builtins.pathExists installerHardware
            then installerHardware
            else ./modules/system/disks-by-label.nix;

          # This machine's own `my.*` choices, if it has any, e.g.
          #   { my.kernel.default = "zen"; my.creative.enable = true; }
          # A module can be a file holding just an attribute set like that.
          # bootstrap.sh --kernel writes it; edit it by hand for the rest.
          settings = dir + "/settings.nix";
          # lib.optional: [ x ] if the condition holds, else [ ].
          machineSettings = nixpkgs.lib.optional (builtins.pathExists settings) settings;
        in
        nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        # Extra arguments handed to every module, next to pkgs, config, lib.
        # `inherit inputs;` is short for `inputs = inputs;`.
        specialArgs = { inherit inputs; };
        # A path to a folder means its default.nix: ./modules/default.nix
        # lists every module.
        modules = [
          ./modules
          disks
          { networking.hostName = hostName; }
        ] ++ machineSettings; # ++ joins two lists
      };

      lib = nixpkgs.lib;

      # Every folder in machines/ is a machine: nothing to add here by hand.
      # bootstrap.sh creates the folder on a new machine. builtins.readDir
      # gives { name = "directory" | "regular" | ...; }; keep the folders.
      machineNames = builtins.attrNames
        (lib.filterAttrs (name: type: type == "directory") (builtins.readDir ./machines));

    in
    {
      # One configuration per machine, plus `vm` for testing (no hardware
      # files: disks by label, which the VM replaces with its own anyway).
      # lib.genAttrs: [ "a" "b" ] -> { a = f "a"; b = f "b"; }
      nixosConfigurations = lib.genAttrs (machineNames ++ [ "vm" ])
        mkHost;

      # Starting points for project environments:
      #   nix flake init -t ~/Projects/NixConfig#cpp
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
