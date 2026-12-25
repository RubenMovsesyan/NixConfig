---
name: skill-dev
description: >-
  Create, test, change and publish agent skills on the user's machines: drafts
  in ~/SkillSandbox, the `skills` command, moving a finished draft to the
  permanent skills or into a skill repo, and adding or updating the skill and
  plugin repos of this machine. Use for "make a skill for this", "turn this
  into a skill", "change that skill", "promote this skill", "add this skill
  repo", "install this plugin", "update my skills", or "where does this skill
  come from".
---

# Skills: sandbox, permanent, repos

`skills list` shows every skill and where it comes from:

| Comes from | Is in | On |
|---|---|---|
| sandbox | `~/SkillSandbox/<name>/` (not a git repo) | this machine, drafts |
| permanent | `$NIXCONFIG/agents/personal/skills/<name>/` (**public** repo) | every machine |
| repo | `~/.local/share/agents/repos/<repo>/` (a clone) | machines that list it |
| system | `$NIXCONFIG/agents/skills/<name>/` | about the system itself |

All are links to the real files: an edit applies in the next agent session.
Never make links in `~/.agents/skills` or `~/.claude/skills` by hand, and never
put a skill there directly.

## A new skill

1. `skills new <name>` makes and links a draft in the sandbox.
2. Write `SKILL.md`. The description decides when agents use it: say what it
   does and the words the user would say. Keep the body to what an agent
   wouldn't do right by itself; long or rarely needed parts go in files next to
   it, linked from it. Refer to its own files by relative path.
3. It must work for Claude Code, Codex and Devin: plain instructions, no tool
   names only one of them has. Scripts must run on macOS too (bash 3.2, or
   Python 3.9 without packages).
4. Test it: run its scripts, then have the user try it in a new session.
5. When the user says it's finished, ask where it goes, then promote it.

To rework an existing skill, edit it where it is. For a bigger change to one
that's in use, copy it to the sandbox under another name first.

## Promoting

- `skills promote <name> permanent`: checks it, moves it into the config repo and
  commits it. That repo is public: first read every file for private project
  names, work details, emails and machine names. Then push, and `rebuild` links
  it. Skills that only work on a Mac also go in `macOnly` in `home/agents.nix`.
- `skills promote <name> <repo> [--in <folder>]`: the same into a cloned repo
  (default folder: `skills`). Look at how that repo is laid out first, and
  follow its own rules for contributions (a branch and a pull request, if it's
  shared).

Work skills go to a work repo, never to permanent. Ask before every push.

## Skill and plugin repos

Listed per machine in `~/.nixos-local/home/skills.nix`, then `rebuild`:

```nix
{
  my.skills.repos.<name> = {
    url = "git@github.com:<owner>/<repo>.git"; # SSH only
    # use = "plugins";      install its plugins instead of linking its skills
    # include = [ "a" ];    only these; exclude = [ "b" ]: all but these
    # paths = [ "dir" ];    where its skills are, if not in skills/
    # ref = "branch";
  };
}
```

A skill is instructions agents will follow: before adding a repo, read what it
has and tell the user, scripts and hooks included. Prefer `include` with the few
that are wanted.

- `skills update [repo]` shows what's new and asks before pulling. Run without a
  terminal it only shows it: go through the changes with the user, then
  `skills update --yes <repo>`.
- A clone with changes of its own that aren't pushed is skipped: commit and push
  those first (ask).
- A repo with a `flake.nix` is meant to be updated through its flake. The command
  doesn't do that yet: tell the user when the first one shows up.
- `skills sync` fixes the links (rebuild runs it too).
