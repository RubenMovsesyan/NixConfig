# Writes the generated parts of the agent skills: text made from the
# configuration itself, so it can't fall behind the code. Used by
# modules/system/agents.nix (the system's my.* options) and home/agents.nix
# (everything else, and the links).
#
# A file holding a function: `import ./reference.nix { inherit lib; }`
# gives the attribute set below.
{ lib }:

let
  # A value as short text, or null when it isn't simple (a package, a big
  # set): those are left out rather than printed half.
  short = v:
    let
      simple = x: builtins.elem (builtins.typeOf x) [ "bool" "int" "float" "null" "string" ];
    in
    if simple v then builtins.toJSON v
    else if builtins.isList v && builtins.all simple v then builtins.toJSON v
    else null;

  # The file an option is declared in, from the repo's top: store paths
  # look like /nix/store/<hash>-source/modules/system/users.nix.
  declaredIn = o:
    lib.concatMapStringsSep ", "
      (d:
        let
          m = builtins.match ".*-source/(.*)" (toString d);
          file = if m == null then toString d else builtins.head m;
        in
        # a folder stands for its default.nix
        if lib.hasSuffix ".nix" file then file else "${file}/default.nix")
      (o.declarations or [ ]);

  oneLine = s: lib.replaceStrings [ "\n" ] [ " " ] (lib.trim s);

  # An option's path from `my` on: Home Manager's options are reached
  # through the system's (home-manager.users.rmovs.my.palette), and
  # `config` here is the user's, which starts at `my`.
  fromMy = loc:
    if loc == [ ] || lib.head loc == "my" then loc else fromMy (lib.tail loc);
in
{
  # The generated files, by their path under agents/skills/. The flake's
  # skills check uses this list: links to these files are fine even though
  # they aren't in the repo.
  generated = [ "nixos-system/options.md" "theming/current.md" "shell-ipc/ipc.md" ];

  # Markdown list of every visible option under `opts` (e.g. options.my),
  # with its type, default, description, where it's declared, and its value
  # in `config` (this machine).
  #   lib.optionAttrSetToDocList: the same list the NixOS manual is made
  #   from; one entry per option, with name, type, description, default,
  #   declarations and loc (its path, as a list).
  options = opts: config:
    let
      visible = lib.filter (o: o.visible != false && !o.internal)
        (lib.optionAttrSetToDocList opts);
      value = o:
        if lib.any (p: p == "<name>" || p == "*") o.loc then null
        else
          let r = builtins.tryEval (short (lib.attrByPath (fromMy o.loc) null config));
          in if r.success then r.value else null;
      entry = o:
        let v = value o; in ''
          - `${lib.concatStringsSep "." (fromMy o.loc)}`: ${o.type}${lib.optionalString (o ? default) "; default `${oneLine (o.default.text or "?")}`"}${lib.optionalString (v != null) "; **here: `${v}`**"}
            ${oneLine (if o.description == null then "" else o.description)}
            (${declaredIn o})
        '';
    in
    lib.concatMapStrings entry visible;
}
