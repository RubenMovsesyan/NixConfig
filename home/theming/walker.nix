# Walker: its settings (home/config/walker/config.toml) and its theme,
# "current": the layout files from home/config/walker/theme/, linked live,
# and its stylesheet with the theme's colours and font added.
{ config, lib, live, ... }:

let
  dir = ../config/walker/theme;
  # Every file in the folder except style.css, linked as it is.
  layouts = lib.filterAttrs (name: _: name != "style.css") (builtins.readDir dir);
in
{
  # lib.mapAttrs' makes a new set with new names: one entry per file.
  xdg.configFile = lib.mapAttrs'
    (name: _: lib.nameValuePair "walker/themes/current/${name}"
      { source = live "config/walker/theme/${name}"; })
    layouts
  // {
    "walker/config.toml".source = live "config/walker/config.toml";
    "walker/themes/current/style.css".text =
      # `@define-color base0D #c9900f;` for every slot ...
      lib.concatStrings (lib.mapAttrsToList
        (name: c: "@define-color ${name} ${c};\n")
        (lib.filterAttrs (name: _: builtins.match "base0[0-9A-F]" name != null) config.my.palette))
      # ... then the stylesheet ...
      + builtins.readFile (dir + "/style.css")
      # ... and the font, last so that it wins.
      + "\n* { font-family: '${config.stylix.fonts.monospace.name}'; }\n";
  };
}
