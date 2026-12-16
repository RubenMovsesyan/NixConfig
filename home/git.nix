# Git, generated into ~/.config/git/config.
{ pkgs, ... }:

{
  programs.git = {
    enable = true;
    lfs.enable = true;

    # Everything below ends up in the config file as-is: `a.b = c;` becomes
    # [a] b = c.
    settings = {
      user.name = "Ruben Movsesyan";
      user.email = "45052185+RubenMovsesyan@users.noreply.github.com";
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
