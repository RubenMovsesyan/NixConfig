"""The `skills` command: agent skills and plugins from other repositories, and
the sandbox for new ones (NOTES.md, "Personal skills, skill repos and plugins").

  skills [list]                 where every skill comes from
  skills sync                   clone missing repos, link their skills, remove
                                links that are no longer wanted (rebuild runs it)
  skills update [repo...]       show what's new in the repos, ask, then pull
  skills new <name>             start a draft in ~/SkillSandbox
  skills promote <name> permanent
  skills promote <name> <repo> [--in <folder>]
                                move a finished draft to my permanent skills
                                (the config repo) or into one of the repos

The repos of this machine: my.skills.repos in ~/.nixos-local/home/skills.nix
(home/skills.nix has the options), then `rebuild`.

Everything it links points into ~/.local/share/agents, which is how it knows
its own links: anything else is left alone. It never deletes a clone or a draft.
"""
import argparse
import json
import os
import re
import shutil
import subprocess
import sys

HOME = os.path.expanduser("~")
DATA = os.path.join(HOME, ".local/share/agents")
REPOS = os.path.join(DATA, "repos")  # clones
SANDBOX = os.path.join(DATA, "sandbox")  # drafts; ~/SkillSandbox links here
CODEX = os.path.join(DATA, "codex")  # one generated marketplace per plugin repo
CONFIG = os.path.join(HOME, ".config/nixconfig/skills.json")  # home/skills.nix
STATE = os.path.join(HOME, ".local/state/nixconfig/skills.json")
AGENTS = os.path.join(HOME, ".agents/skills")  # Codex, Devin
CLAUDE = os.path.join(HOME, ".claude/skills")  # Claude Code
CHECKOUT = os.environ.get("NIXCONFIG") or os.path.join(HOME, ".local/share/nixconfig")

# Folders that hold examples, tests or unfinished work, not skills to use.
SKIP = {"node_modules", "tests", "test", "fixtures", "examples", "in-progress", "deprecated", ".git", ".system"}
NAME = re.compile(r"[a-z0-9]+(-[a-z0-9]+)*$")

problems = 0


def warn(text):
    global problems
    problems += 1
    print("skills: " + text, file=sys.stderr)


def die(text):
    print("skills: " + text, file=sys.stderr)
    sys.exit(1)


def git(repo, *args, check=True, show=False):
    """Run git in a repo; its output, or None if it failed and check is off."""
    env = dict(os.environ)
    if not sys.stdin.isatty():  # a rebuild: fail instead of asking for a password
        env.setdefault("GIT_TERMINAL_PROMPT", "0")
        env.setdefault("GIT_SSH_COMMAND", "ssh -o BatchMode=yes -o ConnectTimeout=10")
    r = subprocess.run(["git"] + (["-C", repo] if repo else []) + list(args),
                       stdout=None if show else subprocess.PIPE, stderr=None if show else subprocess.PIPE,
                       text=True, errors="replace", env=env)
    if r.returncode:
        if check:
            raise RuntimeError("git %s: %s" % (args[0], (r.stderr or "").strip()))
        return None
    return (r.stdout or "").strip()


def ask(question):
    if not sys.stdin.isatty():
        return False
    try:
        return input(question + " [y/N] ").strip().lower() in ("y", "yes")
    except EOFError:
        return False


def load(path, default):
    try:
        with open(path) as f:
            return json.load(f)
    except FileNotFoundError:
        return default


def configured():
    return load(CONFIG, {"repos": {}})["repos"]


def subdirs(path):
    try:
        return sorted(e.name for e in os.scandir(path) if e.is_dir())
    except FileNotFoundError:
        return []


# -------------------------------------------------- finding skills in a repo

def skills_under(folder, depth=3):
    """Skill folders in `folder`: <name>/, or <category>/<name>/ up to 3 deep."""
    found = []
    for name in subdirs(folder):
        path = os.path.join(folder, name)
        if name in SKIP:
            continue
        if os.path.isfile(os.path.join(path, "SKILL.md")):
            found.append(path)
        elif depth > 1:
            found += skills_under(path, depth - 1)
    return found


def find_plugins(clone):
    """{name: folder} of the plugins in a repo: its marketplace, or itself."""
    market = load(os.path.join(clone, ".claude-plugin/marketplace.json"), None)
    found = {}
    if market:
        root = (market.get("metadata") or {}).get("pluginRoot", ".")
        for p in market.get("plugins", []):
            source = p.get("source")
            if isinstance(source, str):  # others live in another repository
                direct = os.path.normpath(os.path.join(clone, source))
                path = direct if os.path.isdir(direct) else os.path.normpath(os.path.join(clone, root, source))
                if (path + os.sep).startswith(clone + os.sep) and os.path.isdir(path):
                    found[p["name"]] = path
    elif os.path.isfile(os.path.join(clone, ".claude-plugin/plugin.json")):
        found[load(os.path.join(clone, ".claude-plugin/plugin.json"), {})["name"]] = clone
    else:
        for name in subdirs(os.path.join(clone, "plugins")):
            path = os.path.join(clone, "plugins", name)
            if os.path.isfile(os.path.join(path, ".claude-plugin/plugin.json")):
                found[name] = path
    return found


def find_skills(clone, repo_name, paths):
    if paths:
        found = []
        for p in paths:
            folder = os.path.normpath(os.path.join(clone, p))
            if os.path.isfile(os.path.join(folder, "SKILL.md")):
                found.append(folder)
            elif os.path.isdir(folder):
                found += skills_under(folder)
            else:
                warn("%s: no folder %s" % (repo_name, p))
        return {os.path.basename(f): f for f in reversed(found)}
    if os.path.isfile(os.path.join(clone, "SKILL.md")):
        return {repo_name: clone}
    found = skills_under(os.path.join(clone, "skills"))
    for plugin in subdirs(os.path.join(clone, "plugins")):
        found += skills_under(os.path.join(clone, "plugins", plugin, "skills"))
    found = found or skills_under(clone, 2)
    # The first of two with the same name wins (hence reversed).
    return {os.path.basename(f): f for f in reversed(found)}


def pick(repo_name, repo, found):
    for wanted in repo["include"] + repo["exclude"]:
        if wanted not in found:
            warn("%s has no %s %s (it has: %s)" % (
                repo_name, repo["use"][:-1], wanted, ", ".join(sorted(found)) or "none"))
    return {n: p for n, p in sorted(found.items())
            if (not repo["include"] or n in repo["include"]) and n not in repo["exclude"]}


# ------------------------------------------------------------------- links

def is_ours(link):
    return os.path.islink(link) and os.readlink(link).startswith(DATA + os.sep)


def separate_claude():
    """Is ~/.claude/skills a folder of its own (not a link to ~/.agents/skills)?"""
    return os.path.realpath(CLAUDE) != os.path.realpath(AGENTS)


def set_links(folder, wanted):
    """Make `folder` hold the wanted links of ours ({name: target}), and no others."""
    os.makedirs(folder, exist_ok=True)
    for name in sorted(os.listdir(folder)):
        link = os.path.join(folder, name)
        if is_ours(link) and wanted.get(name) != os.readlink(link):
            os.unlink(link)
            if name not in wanted:
                print("unlinked %s" % link.replace(HOME, "~"))
    for name, target in sorted(wanted.items()):
        link = os.path.join(folder, name)
        if is_ours(link):
            continue
        if os.path.lexists(link):
            warn("%s is taken by something else: %s not linked" % (link.replace(HOME, "~"), target.replace(HOME, "~")))
            continue
        os.symlink(target, link)
        print("linked %s -> %s" % (link.replace(HOME, "~"), target.replace(HOME, "~")))


def collect():
    """What should be linked: (skills, plugins, clones that are missing)."""
    skills, plugins, missing = {}, {}, []
    for name in subdirs(SANDBOX):  # drafts first: they win over a repo's version
        path = os.path.join(SANDBOX, name)
        if os.path.isfile(os.path.join(path, "SKILL.md")):
            skills[name] = path
        elif os.path.isfile(os.path.join(path, ".claude-plugin/plugin.json")):
            plugins[name] = (path, "sandbox")
    for repo_name, repo in sorted(configured().items()):
        clone = os.path.join(REPOS, repo_name)
        if not os.path.isdir(clone):
            missing.append(repo_name)
            continue
        if repo["use"] == "plugins":
            found = find_plugins(clone)
            for n, p in pick(repo_name, repo, found).items():
                if n in plugins:
                    warn("plugin %s is in two places: using %s" % (n, plugins[n][0].replace(HOME, "~")))
                else:
                    plugins[n] = (p, repo_name)
        else:
            found = find_skills(clone, repo_name, repo["paths"])
            for n, p in pick(repo_name, repo, found).items():
                if n in skills:
                    warn("skill %s is in two places: using %s" % (n, skills[n].replace(HOME, "~")))
                else:
                    skills[n] = p
        if not found:
            warn("%s: found no %s" % (repo_name, repo["use"]))
    return skills, plugins, missing


# ----------------------------------------------------------------- plugins

def agent(*args):
    r = subprocess.run(list(args), stdin=subprocess.DEVNULL, capture_output=True, text=True, errors="replace")
    if r.returncode:
        warn("%s: %s" % (" ".join(args[:4]), (r.stderr or r.stdout).strip()[-300:]))
    return r.returncode == 0


def sync_codex(plugins, state):
    """Codex installs a copy of a plugin from a marketplace: make one per repo,
    and install again when the plugin's files changed."""
    done = state.setdefault("codex", {})
    if not shutil.which("codex") or not (plugins or done):
        return
    by_repo = {}
    for name, (path, repo) in plugins.items():
        by_repo.setdefault(repo, {})[name] = path
    wanted = {"%s@skills-%s" % (n, repo): (n, repo) for repo, ps in by_repo.items() for n in ps}
    for plugin in [p for p in done if p not in wanted]:
        if agent("codex", "plugin", "remove", plugin):
            del done[plugin]
            print("codex: removed %s" % plugin)
    for repo, ps in by_repo.items():
        market = os.path.join(CODEX, repo)
        version = {n: stamp(p) for n, p in ps.items()}
        if all(done.get("%s@skills-%s" % (n, repo)) == version[n] for n in ps):
            continue
        shutil.rmtree(market, ignore_errors=True)
        os.makedirs(os.path.join(market, ".claude-plugin"))
        for n, p in ps.items():  # copies: a marketplace may not reach outside its folder
            shutil.copytree(p, os.path.join(market, "plugins", n), symlinks=True,
                            ignore=shutil.ignore_patterns(".git", "node_modules"))
        with open(os.path.join(market, ".claude-plugin/marketplace.json"), "w") as f:
            json.dump({"name": "skills-" + repo, "owner": {"name": "skills"}, "plugins": [
                {"name": n, "source": "./plugins/" + n, "description": n} for n in sorted(ps)]}, f, indent=2)
        if not agent("codex", "plugin", "marketplace", "add", market):
            continue
        for n in sorted(ps):
            plugin = "%s@skills-%s" % (n, repo)
            if done.get(plugin) == version[n]:
                continue
            if plugin in done:
                agent("codex", "plugin", "remove", plugin)
            if agent("codex", "plugin", "add", plugin):
                done[plugin] = version[n]
                print("codex: installed %s" % plugin)
    for name in subdirs(CODEX):
        if name not in by_repo and not any(p.endswith("@skills-" + name) for p in done):
            agent("codex", "plugin", "marketplace", "remove", "skills-" + name)
            shutil.rmtree(os.path.join(CODEX, name))


def stamp(path):
    """Changes whenever a file in the folder does."""
    newest, count = 0, 0
    for base, dirs, files in os.walk(path):
        dirs[:] = [d for d in dirs if d not in (".git", "node_modules")]
        for f in files:
            st = os.lstat(os.path.join(base, f))
            newest, count = max(newest, st.st_mtime_ns), count + 1
    return "%d-%d" % (count, newest)


def sync_devin(plugins, state):
    """Devin links a local plugin folder in place (--local: this machine only)."""
    done = state.setdefault("devin", {})
    if not shutil.which("devin"):
        return
    wanted = {n: p for n, (p, _) in plugins.items()}
    for n in [n for n in done if wanted.get(n) != done[n]]:
        if agent("devin", "plugins", "remove", n):
            del done[n]
            print("devin: removed %s" % n)
    for n, p in sorted(wanted.items()):
        if n not in done and agent("devin", "plugins", "install", "--local", "--yes", p):
            done[n] = p
            print("devin: installed %s" % n)


# ---------------------------------------------------------------- commands

def clone_missing(names):
    for name in names:
        repo, clone = configured()[name], os.path.join(REPOS, name)
        print("cloning %s" % name, flush=True)
        os.makedirs(REPOS, exist_ok=True)
        try:
            git(None, "clone", "--quiet", *(["--branch", repo["ref"]] if repo["ref"] else []), "--", repo["url"], clone)
        except RuntimeError as e:
            warn("couldn't clone %s (try `skills sync` in a terminal): %s" % (name, e))


def sync():
    os.makedirs(SANDBOX, exist_ok=True)
    _, _, missing = collect_quiet()
    clone_missing(missing)
    skills, plugins, _ = collect()
    set_links(AGENTS, skills)
    if separate_claude():
        # Claude Code loads a plugin folder (with a plugin.json) from there too.
        both = dict(skills)
        for n, (p, _) in plugins.items():
            if not os.path.isfile(os.path.join(p, ".claude-plugin/plugin.json")):
                warn("plugin %s has no .claude-plugin/plugin.json: Claude Code can't load it from here" % n)
            elif n in both:
                warn("plugin %s has the same name as a skill: not linked for Claude Code" % n)
            else:
                both[n] = p
        set_links(CLAUDE, both)
    elif plugins:
        warn("~/.claude/skills is a link to ~/.agents/skills: plugins not linked for Claude Code")
    state = load(STATE, {})
    before = json.dumps(state, sort_keys=True)
    sync_codex(plugins, state)
    sync_devin(plugins, state)
    if json.dumps(state, sort_keys=True) != before:
        os.makedirs(os.path.dirname(STATE), exist_ok=True)
        with open(STATE, "w") as f:
            json.dump(state, f, indent=2)
    for name in subdirs(REPOS):
        if name not in configured():
            print("%s is no longer listed; its clone is still in %s" % (name, os.path.join(REPOS, name).replace(HOME, "~")))


def collect_quiet():
    """collect(), without its warnings (they come again after cloning)."""
    global problems, warn
    real, count = warn, problems
    warn = lambda text: None
    try:
        return collect()
    finally:
        warn, problems = real, count


def update(names, yes):
    repos = configured()
    for name in names or sorted(repos):
        if name not in repos:
            die("no repo %s here (there are: %s)" % (name, ", ".join(sorted(repos)) or "none"))
        clone = os.path.join(REPOS, name)
        if not os.path.isdir(clone):
            continue  # sync clones it
        try:
            url = git(clone, "remote", "get-url", "origin")
            if url != repos[name]["url"]:
                warn("%s: the clone is from %s, the configuration says %s: skipped" % (name, url, repos[name]["url"]))
                continue
            git(clone, "fetch", "--quiet", "origin")
            if git(clone, "status", "--porcelain"):
                warn("%s has uncommitted changes: skipped (%s)" % (name, clone.replace(HOME, "~")))
                continue
            if git(clone, "rev-parse", "--verify", "--quiet", "@{upstream}", check=False) is None:
                warn("%s isn't on a branch that follows origin: skipped" % name)
                continue
            ahead, behind = git(clone, "rev-list", "--left-right", "--count", "HEAD...@{upstream}").split()
            if ahead != "0":
                warn("%s has %s commit(s) that aren't pushed: skipped (%s)" % (name, ahead, clone.replace(HOME, "~")))
                continue
            if behind == "0":
                print("%s: up to date" % name)
                continue
            print("\n%s: %s new commit(s)" % (name, behind))
            print(git(clone, "log", "--oneline", "--no-decorate", "-20", "HEAD..@{upstream}"))
            print(git(clone, "diff", "--stat", "HEAD...@{upstream}"))
            # Skills are instructions the agents follow: nothing new without a look.
            if not yes:
                if not sys.stdin.isatty():
                    print("not updated (no terminal to ask in): skills update --yes %s" % name)
                    continue
                if ask("Show the full diff?"):
                    git(clone, "diff", "HEAD...@{upstream}", show=True, check=False)
                if not ask("Update %s?" % name):
                    continue
            git(clone, "merge", "--quiet", "--ff-only", "@{upstream}")
            print("%s: updated" % name)
        except RuntimeError as e:
            warn("%s: %s" % (name, e))
    sync()


def new(name):
    if not NAME.match(name) or len(name) > 64:
        die("a name is lowercase letters, digits and single hyphens, at most 64")
    path = os.path.join(SANDBOX, name)
    if os.path.lexists(path):
        die("%s exists" % path)
    os.makedirs(path)
    with open(os.path.join(path, "SKILL.md"), "w") as f:
        f.write("---\nname: %s\ndescription: >-\n  TODO: what it does, and when to use it (the words the user would say).\n---\n\n"
                "# %s\n\nTODO\n" % (name, name))
    sync()
    print("draft: ~/SkillSandbox/%s/SKILL.md (new agent sessions see it)" % name)


def promote(name, to, folder):
    source = os.path.join(SANDBOX, name)
    if not os.path.isfile(os.path.join(source, "SKILL.md")):
        die("no draft %s in ~/SkillSandbox" % name)
    if to == "permanent":
        repo, folder = CHECKOUT, "agents/personal/skills"
    else:
        if to not in configured():
            die("no repo %s here (there are: %s)" % (to, ", ".join(sorted(configured())) or "none"))
        repo = os.path.join(REPOS, to)
        folder = folder or "skills"
    if not os.path.isdir(os.path.join(repo, ".git")):
        die("%s isn't there; run `skills sync`" % repo)
    target = os.path.normpath(os.path.join(repo, folder, name))
    if not target.startswith(repo + os.sep):
        die("--in must be a folder inside the repo")
    if os.path.lexists(target):
        die("%s exists already: move the draft's changes over by hand" % target)
    checker = os.path.join(CHECKOUT, "agents/check-skills.sh")
    if os.path.isfile(checker):
        # It checks folders of skills: give it one with only this draft.
        import tempfile
        with tempfile.TemporaryDirectory() as tmp:
            shutil.copytree(source, os.path.join(tmp, name), symlinks=True)
            if subprocess.run(["bash", checker, tmp]).returncode:
                die("fix the draft first")
    text = open(os.path.join(source, "SKILL.md")).read()
    if "TODO:" in text.split("---")[1]:
        die("the description is still a TODO")
    shutil.copytree(source, target, symlinks=True, ignore=shutil.ignore_patterns(".DS_Store", "__pycache__"))
    try:
        rel = os.path.relpath(target, repo)
        git(repo, "add", "--", rel)
        git(repo, "commit", "--quiet", "-m", "Add the %s skill" % name, "--", rel)
    except RuntimeError as e:
        die("copied to %s, but not committed: %s\nThe draft is still in the sandbox." % (target, e))
    shutil.rmtree(source)
    print("moved to %s and committed there" % target.replace(HOME, "~"))
    if to != "permanent":
        sync()
        if ask("Push it to %s?" % configured()[to]["url"]):
            git(repo, "push", show=True)
        else:
            print("not pushed: git -C %s push" % repo)
    else:
        sync()
        print("next: git -C %s push, then `rebuild` links it (on every machine)" % CHECKOUT)


def list_all():
    def origin(link):
        target = os.readlink(link) if os.path.islink(link) else None
        if target is None:
            return "a folder there (installed by something else)"
        if not os.path.exists(link):
            return "DEAD LINK to " + target
        real = os.path.realpath(link)
        for base, label in ((SANDBOX, "sandbox"), (os.path.join(CHECKOUT, "agents/personal"), "permanent"),
                            (os.path.join(CHECKOUT, "agents/skills"), "system")):
            if real.startswith(os.path.realpath(base) + os.sep):
                return label
        if real.startswith(os.path.realpath(REPOS) + os.sep):
            return "repo " + os.path.relpath(real, os.path.realpath(REPOS)).split(os.sep)[0]
        return "generated at rebuild" if real.startswith("/nix/store/") else real

    rows = {}
    for folder in (AGENTS, CLAUDE):
        for name in sorted(os.listdir(folder)) if os.path.isdir(folder) else []:
            if not name.startswith("."):
                rows.setdefault(name, origin(os.path.join(folder, name)))
    for name, where in sorted(rows.items(), key=lambda r: (r[1], r[0])):
        print("%-28s %s" % (name, where))
    for name, repo in sorted(configured().items()):
        there = "" if os.path.isdir(os.path.join(REPOS, name)) else "  (not cloned: skills sync)"
        print("repo %s: %s, as %s%s" % (name, repo["url"], repo["use"], there))


def main():
    if os.environ.get("NIXCONFIG_SHELL"):
        die("not in the carry-in shell")
    p = argparse.ArgumentParser(prog="skills", description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest="command")
    sub.add_parser("list")
    sub.add_parser("sync")
    u = sub.add_parser("update")
    u.add_argument("repos", nargs="*")
    u.add_argument("--yes", action="store_true", help="don't ask")
    sub.add_parser("new").add_argument("name")
    m = sub.add_parser("promote")
    m.add_argument("name")
    m.add_argument("to", help="permanent, or one of the repos")
    m.add_argument("--in", dest="folder", help="folder in the repo (default: skills)")
    a = p.parse_args()
    if a.command == "sync":
        sync()
    elif a.command == "update":
        update(a.repos, a.yes)
    elif a.command == "new":
        new(a.name)
    elif a.command == "promote":
        promote(a.name, a.to, a.folder)
    else:
        list_all()
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
