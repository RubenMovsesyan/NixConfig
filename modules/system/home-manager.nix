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
    # A path, not `import ../../home`: given the file, the module system
    # knows where each option is declared (error messages, the skills'
    # options list); an imported function has lost its file name.
    # For the main user, whatever its name (modules/system/users.nix).
    users.${config.my.user.name} = ../../home;
  };
}
