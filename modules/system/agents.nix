# The system's my.* options, written out for the agent skills (the
# generated `this-machine` skill's options.md, made by home/agents.nix).
#
# Every NixOS module can take `options`: all declared options, with their
# types, defaults, descriptions and where they're declared. Home Manager
# modules can't see the system's `options` (they get only its `config`, as
# osConfig), so the text is made here and handed over in an option.
{ lib, options, config, ... }:

let
  reference = import ../../agents/reference.nix { inherit lib; };
in
{
  options.my.agents.systemOptions = lib.mkOption {
    type = lib.types.str;
    readOnly = true;
    internal = true; # not an option to set: left out of the list itself
    description = "The system's my.* options as Markdown, for the agent skills.";
  };

  config.my.agents.systemOptions = reference.options options.my config;
}
