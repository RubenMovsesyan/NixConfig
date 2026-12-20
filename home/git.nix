# Git, generated into ~/.config/git/config.
{ config, lib, pkgs, ... }:

{
  programs.git = {
    enable = true;
    lfs.enable = true;

    # Everything below ends up in the config file as-is: `a.b = c;` becomes
    # [a] b = c.
    settings = {
      # From the machine's settings (my.user.fullName, my.git.email:
      # home/my.nix), so they aren't in the repo. lib.mkIf:
      # left out when there is none (git asks when committing).
      user.name = lib.mkIf (config.my.user.fullName != null) config.my.user.fullName;
      user.email = lib.mkIf (config.my.git.email != null) config.my.git.email;
      init.defaultBranch = "main";

      alias.lg = "log --color --graph --pretty=format:'%Cred%h%Creset -%C(yellow)%d%Creset %s %Cgreen(%cr) %C(bold blue)<%an>%Creset' --abbrev-commit --all";

      # Git LFS, with Hugging Face's xet transfer agent.
      lfs.concurrenttransfers = 3;
      # Git sections have ONE level of subsection: here it is
      # "customtransfer.xet", so it must be quoted as one name.
      lfs."customtransfer.xet" = {
        path = "git-xet";
        args = "transfer";
        concurrent = true;
      };
    };

    # Global gitignore.
    ignores = [ "**/.claude/settings.local.json" ];
  };

  home.packages = [ pkgs.git-xet ];
}
