# Home Manager as part of NixOS: one `nixos-rebuild switch` updates the
# system and my dotfiles together. The user setup itself is in home/.
{ config, inputs, ... }:

{
  imports = [ inputs.home-manager.nixosModules.home-manager ];

  home-manager = {
    useGlobalPkgs = true; # same pkgs (and allowUnfree) as the system
    useUserPackages = true; # user packages go in /etc/profiles, like system ones
    extraSpecialArgs = { inherit inputs; };
    # If a file is in the way of a link (e.g. one unlocked with `dotfiles
    # edit` and forgotten), move it aside as <file>.hm-backup instead of
    # failing the rebuild.
    backupFileExtension = "hm-backup";
    # Paths, not `import ../../home`: given the file, the module system
    # knows where each option is declared (error messages, the skills'
    # options list); an imported function has lost its file name.
    # For the main user, whatever its name (modules/system/users.nix):
    # what every machine shares + the Linux desktop.
    users.${config.my.user.name}.imports = [ ../../home ../../home/linux.nix ];

    # The machine's answers, which Home Manager has as options of its own
    # (home/my.nix; on the Mac they're set there directly). sharedModules:
    # modules added to every user's Home Manager configuration.
    sharedModules = [{
      my.user = { inherit (config.my.user) name fullName; };
      my.git.email = config.my.git.email;
      my.theme = config.my.theme;
      # A NixOS machine always has our desktop.
      my.desktop.enable = true;
      my.machineLocal.files = config.my.machineLocal.files;
    }];
  };
}
