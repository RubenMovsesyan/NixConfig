#!/usr/bin/env python3
"""Write a trimmed patch of a repository's changes and load it into Hunk.

Only the changes worth reading: whole files (tests, docs, lock files, ...) and
single lines (comment blocks, imports, ...) are left out. Line numbers in the
patch are the real ones, so comments land on the right lines: a hidden line just
ends one hunk and the next starts after it.

The patch is for reading only, not for `git apply`. It is written to the
repository's git directory (vibe-review.patch), so git never sees it. Nothing
else in the repository is changed.

Exit codes: 0 ok, 1 error, 2 nothing left to review, 3 no Hunk window open here,
4 several Hunk windows open here (pass --session).
"""
import argparse
import collections
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile

CONTEXT = 3  # unchanged lines shown around a change

# ---------------------------------------------------------- what to leave out

LOCK = re.compile(
    r"(^|/)([^/]*\.lock|package-lock\.json|pnpm-lock\.yaml|npm-shrinkwrap\.json"
    r"|go\.sum|bun\.lockb|Package\.resolved)$")
TEST = re.compile(
    r"(^|/)(tests?|__tests__|specs?|testdata|fixtures|__snapshots__)/"
    r"|(^|/)test_[^/]*$|[^/](_test|_spec|\.test|\.spec)\.\w+$|\.snap$")
DOCS = re.compile(r"(^|/)docs?/|\.(md|mdx|rst|adoc|txt)$|(^|/)(LICENSE|COPYING|NOTICE)[^/]*$", re.I)
NOT_DOCS = re.compile(r"(^|/)(CMakeLists|requirements[^/]*|constraints[^/]*)\.txt$")
GENERATED = re.compile(r"\.min\.(js|css)$|\.(pb|g)\.\w+$|_pb2\w*\.py$|\.svg$")
GENERATED_MARK = re.compile(r"@generated|do not edit", re.I)

C_LIKE = set("c h cc hh cpp hpp cxx hxx ipp inl m mm metal glsl vert frag comp wgsl hlsl cu cuh "
             "js jsx ts tsx mjs cjs java kt kts swift go rs cs scala php dart zig qml proto css scss".split())
HASH = set("py pyi sh bash zsh fish rb pl nix toml yaml yml cmake mk r jl tf conf ini just".split())
DASH = set("lua sql hs elm ada".split())
HASH_NAMES = {"Makefile", "Dockerfile", "CMakeLists.txt", "justfile", ".gitignore", ".envrc"}
# Indentation is meaning here: whitespace-only changes are real changes.
INDENTED = set("py pyi yaml yml mk".split())

C_FAMILY = set("c h cc hh cpp hpp cxx hxx ipp inl m mm metal cu cuh".split())
JS_FAMILY = set("js jsx ts tsx mjs cjs".split())


def ext(path):
    name = os.path.basename(path)
    return name.rsplit(".", 1)[1].lower() if "." in name else ""


def comment_kind(path):
    e = ext(path)
    if os.path.basename(path) in HASH_NAMES or e in HASH:
        return "hash"
    return "c" if e in C_LIKE else "dash" if e in DASH else None


def file_reason(path, lines):
    if LOCK.search(path):
        return "lock file"
    if TEST.search(path):
        return "tests"
    if DOCS.search(path) and not NOT_DOCS.search(path):
        return "docs"
    head = [l.text for l in lines if l.new][:5]
    if GENERATED.search(path) or any(
            GENERATED_MARK.search(t) and t.lstrip()[:1] in "#/*-<;" for t in head if t.strip()):
        return "generated"
    return None


# -------------------------------------------------------------- reading diffs

class Line:
    __slots__ = ("tag", "text", "old", "new", "hidden")

    def __init__(self, tag, text, old, new):
        self.tag, self.text, self.old, self.new, self.hidden = tag, text, old, new, None


class File:
    def __init__(self, header):
        self.header, self.lines, self.path = header, [], None


def git(*args, env=None):
    r = subprocess.run(["git", "-c", "core.quotePath=false"] + list(args), capture_output=True, env=env)
    if r.returncode:
        raise RuntimeError(r.stderr.decode(errors="replace").strip())
    return r.stdout.decode("utf-8", errors="replace")


def parse(diff):
    """The files of a diff made with unlimited context (one hunk per file)."""
    files, cur, in_hunk, old, new = [], None, False, 0, 0
    for raw in diff.split("\n"):
        if raw.startswith("diff --git "):
            cur, in_hunk = File([raw]), False
            files.append(cur)
        elif cur is None:
            continue
        elif raw.startswith("@@ ") and (m := re.match(r"@@ -(\d+)(?:,\d+)? \+(\d+)", raw)):
            in_hunk, old, new = True, int(m.group(1)) or 1, int(m.group(2)) or 1
        elif not in_hunk:
            cur.header.append(raw)
        elif raw[:1] == "+":
            cur.lines.append(Line("+", raw[1:], None, new)); new += 1
        elif raw[:1] == "-":
            cur.lines.append(Line("-", raw[1:], old, None)); old += 1
        elif raw[:1] == " ":
            cur.lines.append(Line(" ", raw[1:], old, new)); old += 1; new += 1
    for f in files:
        names = {}
        for h in f.header:
            for key in ("--- a/", "+++ b/", "rename to "):
                if h.startswith(key):
                    names[key] = h[len(key):].rstrip("\t")
        f.path = names.get("+++ b/") or names.get("rename to ") or names.get("--- a/") \
            or f.header[0].split(" b/", 1)[-1]
    return files


def read_changes(base):
    """Changes from `base` to the files as they are now, untracked ones included."""
    index = git("rev-parse", "--git-path", "index").strip()
    fd, tmp = tempfile.mkstemp()
    os.close(fd)
    try:
        # A copy of the index: untracked files are added to that, not the real one.
        if os.path.exists(index):
            shutil.copyfile(index, tmp)
        else:
            os.unlink(tmp)
        env = dict(os.environ, GIT_INDEX_FILE=tmp)
        git("add", "--intent-to-add", ".", env=env)
        args = ["diff", "-M", "--no-color", "--no-ext-diff", "--no-textconv",
                "--src-prefix=a/", "--dst-prefix=b/", "-U1000000"]
        exact = parse(git(*args, base, "--", env=env))
        loose = {f.path: f for f in parse(git(*args, "-w", base, "--", env=env))}
    finally:
        if os.path.exists(tmp):
            os.unlink(tmp)
    out = []
    for f in exact:
        if ext(f.path) in INDENTED or not f.lines:
            out.append(f)
        else:  # not in `loose`, or without lines there: only whitespace changed
            g = loose.get(f.path)
            f.lines = g.lines if g else []
            f.whitespace_only = not f.lines
            out.append(f)
    return out


def find_base(explicit):
    """(commit to compare with, how to describe the scope)."""
    head = git("rev-parse", "HEAD").strip()
    if explicit:
        return git("merge-base", "HEAD", explicit).strip(), "branch since %s + uncommitted" % explicit
    if git("status", "--porcelain").strip():
        return head, "uncommitted changes"
    # Never the branch's own upstream: once pushed, that has the same commits.
    candidates = ["origin/HEAD", "origin/main", "origin/master", "main", "master", "develop", "dev"]
    for ref in candidates:
        try:
            fork = git("merge-base", "HEAD", ref).strip()
        except RuntimeError:
            continue
        if fork != head:
            return fork, "branch since %s" % ref
    raise RuntimeError("no uncommitted changes, and no commits beyond a base branch "
                       "(tried %s); pass --base" % ", ".join(candidates))


# ------------------------------------------------------------- hiding lines

def comment_runs(texts, kind, python):
    """For each line of one side of a file: None, "single" or "block"."""
    marks, in_block, quote, last_code = [None] * len(texts), False, None, ""
    doc = [False] * len(texts)
    for i, t in enumerate(texts):
        s = t.strip()
        if quote:
            marks[i], doc[i] = "c", True
            if quote in s:
                quote = None
            continue
        if in_block:
            marks[i], doc[i] = "c", True
            in_block = "*/" not in s
            continue
        if not s:
            continue
        if python and s[:3] in ('"""', "'''") and (not last_code or last_code.endswith(":")):
            marks[i], doc[i] = "c", True
            if s[:3] not in s[3:]:
                quote = s[:3]
            continue
        if kind == "c" and s.startswith("/*"):
            if "*/" not in s:
                marks[i], doc[i], in_block = "c", True, True
                continue
            if s.endswith("*/") and s.index("*/") == len(s) - 2:
                marks[i], doc[i] = "c", s.startswith("/**")
                continue
        elif kind == "c" and s.startswith("//"):
            marks[i], doc[i] = "c", s.startswith(("///", "//!"))
            continue
        elif kind == "hash" and s.startswith("#") and not s.startswith("#!"):
            marks[i] = "c"
            continue
        elif kind == "dash" and s.startswith("--"):
            marks[i], doc[i] = "c", s.startswith("---")
            continue
        last_code = s
    out, i = [None] * len(texts), 0
    while i < len(texts):
        j = i
        while j < len(texts) and marks[j]:
            j += 1
        for k in range(i, j):
            out[k] = "block" if j - i > 1 or doc[k] else "single"
        i = max(j, i + 1)
    return out


def import_lines(texts, path):
    """Which lines of one side are imports or forward declarations."""
    e, out, until = ext(path), [False] * len(texts), None
    for i, t in enumerate(texts):
        s = t.strip()
        if until:
            out[i] = True
            if until.search(s):
                until = None
            continue
        if e in C_FAMILY:
            out[i] = bool(re.match(r"#\s*(include|import|pragma once)\b|@import\b"
                                   r"|(class|struct|enum class|enum)\s+[\w:]+(\s*:\s*[\w:]+)?;$|@class\b.*;$", s))
        elif e in ("py", "pyi"):
            if re.match(r"import \w|from \S+ import\b", s):
                out[i] = True
                if "(" in s and ")" not in s:
                    until = re.compile(r"\)")
        elif e in JS_FAMILY:
            if re.match(r"import\b(?!\s*[(.])|export\s+(\*|\{[^}]*\})\s+from\b", s):
                out[i] = True
                if not re.search(r"['\"]", s):
                    until = re.compile(r"['\"]")
        elif e == "rs":
            if re.match(r"(pub(\([^)]*\))?\s+)?(use\s|mod\s+\w+;|extern crate\b)", s):
                out[i] = True
                if ";" not in s:
                    until = re.compile(r";")
        elif e == "go":
            if re.match(r"import\b|package\b", s):
                out[i] = True
                if s.endswith("("):
                    until = re.compile(r"^\)")
        elif e in ("java", "kt", "kts", "swift", "scala", "dart", "qml"):
            out[i] = bool(re.match(r"(import|package)\s", s))
        elif e == "cs":
            out[i] = bool(re.match(r"using\s+[\w.=\s]+;$", s))
    return out


def hide_lines(f):
    kind, python = comment_kind(f.path), ext(f.path) in ("py", "pyi")
    for side in ("old", "new"):
        lines = [l for l in f.lines if getattr(l, side)]
        texts = [l.text for l in lines]
        comments = comment_runs(texts, kind, python) if kind else [None] * len(texts)
        imports = import_lines(texts, f.path)
        for l, c, imp in zip(lines, comments, imports):
            if l.tag == " " and side == "old":
                continue  # unchanged lines are judged once, in the new file
            if c == "block":
                l.hidden = "comment blocks"
            elif imp:
                l.hidden = "imports"


def blocks(lines):
    """Index ranges of consecutive changed lines."""
    i = 0
    while i < len(lines):
        if lines[i].tag == " ":
            i += 1
            continue
        j = i
        while j < len(lines) and lines[j].tag != " ":
            j += 1
        yield i, j
        i = j


def parse_spec(spec):
    m = re.match(r"(.+?):(\d+)(?:-(\d+))?$", spec)
    if not m:
        return spec.rstrip("/"), None
    a = int(m.group(2))
    return m.group(1), (a, int(m.group(3) or a))


def matches(path, wanted):
    return path == wanted or path.startswith(wanted + "/")


def apply_range(f, rng, hidden):
    """Hide or show lines rng (new file), and the old lines they replaced."""
    hit = 0
    for i, j in blocks(f.lines):
        part = f.lines[i:j]
        added = [l for l in part if l.new]
        inside = [l for l in added if rng[0] <= l.new <= rng[1]]
        for l in inside:
            l.hidden = hidden
        hit += len(inside)
        if added and len(inside) == len(added):
            for l in part:
                l.hidden = hidden
        elif not added:  # only removed lines: they sit before the next new line
            after = next((l.new for l in f.lines[j:] if l.new), None)
            before = next((l.new for l in reversed(f.lines[:i]) if l.new), 0)
            if rng[0] <= (after or before) <= rng[1]:
                for l in part:
                    l.hidden = hidden
                hit += len(part)
    return hit


def hide_blanks(f):
    """Changed blank lines stay only between two shown changed lines."""
    ls = f.lines
    for i, l in enumerate(ls):
        if l.tag == " " or l.hidden or l.text.strip():
            continue
        ends = []
        for step in (-1, 1):
            k = i + step
            while 0 <= k < len(ls) and ls[k].tag != " " and not ls[k].hidden and not ls[k].text.strip():
                k += step
            ends.append(0 <= k < len(ls) and ls[k].tag != " " and not ls[k].hidden)
        if not all(ends):
            l.hidden = "blank"


# ------------------------------------------------------------ writing hunks

def render(f):
    ls, keep = f.lines, set()
    for i, l in enumerate(ls):
        if l.tag == " " or l.hidden:
            continue
        keep.add(i)
        for step in (-1, 1):
            for d in range(1, CONTEXT + 1):
                k = i + step * d
                if not 0 <= k < len(ls) or ls[k].hidden:
                    break
                keep.add(k)
    out, i = list(f.header), 0
    next_old = next_new = 1
    while i < len(ls):
        if i not in keep:
            next_old, next_new = (ls[i].old or next_old - 1) + 1, (ls[i].new or next_new - 1) + 1
            i += 1
            continue
        j = i
        while j < len(ls) and j in keep:
            j += 1
        part = ls[i:j]
        n_old, n_new = sum(1 for l in part if l.old), sum(1 for l in part if l.new)
        # A side without lines names the line before it (as git does).
        out.append("@@ -%d,%d +%d,%d @@" % (next_old - (not n_old), n_old, next_new - (not n_new), n_new))
        out += [l.tag + l.text for l in part]
        next_old, next_new = next_old + n_old, next_new + n_new
        i = j
    return out


# --------------------------------------------------------------------- hunk

def hunk(*args):
    try:
        r = subprocess.run(["hunk", "session"] + list(args), capture_output=True, text=True)
    except FileNotFoundError:
        raise RuntimeError("hunk isn't installed")
    if r.returncode:
        raise RuntimeError("hunk session %s: %s" % (args[0], (r.stderr or r.stdout).strip()))
    return r.stdout


def find_session(top, wanted):
    if wanted:
        return wanted
    found = []
    for s in json.loads(hunk("list", "--json"))["sessions"]:
        # The window's folder, not its repoRoot: that is empty once a patch is loaded.
        r = subprocess.run(["git", "-C", s["cwd"], "rev-parse", "--show-toplevel"], capture_output=True, text=True)
        if r.returncode == 0 and os.path.realpath(r.stdout.strip()) == top:
            found.append(s)
    if not found:
        print("no Hunk window open in %s: ask the user to run `hunk diff` there" % top, file=sys.stderr)
        sys.exit(3)
    if len(found) > 1:
        print("several Hunk windows open here; pass --session <id>:", file=sys.stderr)
        for s in found:
            print("  %s  %s  (%s)" % (s["sessionId"], s["title"], s["cwd"]), file=sys.stderr)
        sys.exit(4)
    return found[0]["sessionId"]


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--base", metavar="REF", help="review everything since the branch left REF, uncommitted changes "
                   "included (default: uncommitted changes, or the branch if there are none)")
    p.add_argument("--only", action="append", default=[], metavar="PATH", help="only this file or folder (repeatable)")
    p.add_argument("--hide", action="append", default=[], metavar="PATH[:A-B]",
                   help="leave out a file, a folder, or lines A-B of the new file (repeatable)")
    p.add_argument("--show", action="append", default=[], metavar="PATH[:A-B]",
                   help="show it even if it would be left out (repeatable; wins over --hide)")
    p.add_argument("--order", action="append", default=[], metavar="PATH", help="put this file or folder first "
                   "(repeatable, in order; the rest follows)")
    p.add_argument("--open", action="store_true", help="load the patch into the Hunk window open in this repository")
    p.add_argument("--session", metavar="ID", help="use this Hunk window")
    p.add_argument("--session-only", action="store_true", help="only print the id of the Hunk window open here")
    a = p.parse_args()

    top = os.path.realpath(git("rev-parse", "--show-toplevel").strip())
    os.chdir(top)
    if a.session_only:
        print(find_session(top, a.session))
        return 0

    base, scope = find_base(a.base)
    hides, shows = [parse_spec(s) for s in a.hide], [parse_spec(s) for s in a.show]
    unused = {s for s in a.hide + a.show + a.only + a.order}
    left_out, line_counts, shown = collections.defaultdict(list), collections.Counter(), []

    def used(path, specs):
        hit = [s for s in specs if matches(path, parse_spec(s)[0])]
        if any(parse_spec(s)[1] is None for s in hit):
            unused.difference_update(s for s in hit if parse_spec(s)[1] is None)
            return True
        return False

    for f in read_changes(base):
        if a.only and not used(f.path, a.only):
            continue
        force = used(f.path, a.show)
        if used(f.path, a.hide) and not force:
            left_out["hidden by you"].append(f.path)
            continue
        if not f.lines:
            why = "formatting only" if getattr(f, "whitespace_only", False) else \
                "renamed only" if any(h.startswith("rename to ") for h in f.header) else "binary, empty or mode only"
            left_out[why].append(f.path)
            continue
        if any(l.tag != " " and l.text.startswith("Subproject commit ") for l in f.lines):
            left_out["submodule"].append(f.path)
            continue
        why = file_reason(f.path, f.lines)
        if why and not force and not any(path == f.path and rng for path, rng in shows):
            left_out[why].append(f.path)
            continue
        if why and not force:  # normally left out, but some of its lines are asked for
            for l in f.lines:
                l.hidden = why
        elif not force:
            hide_lines(f)
        for specs, texts, value in ((hides, a.hide, "hidden by you"), (shows, a.show, None)):
            for (path, rng), text in zip(specs, texts):
                if rng and path == f.path and apply_range(f, rng, value):
                    unused.discard(text)
        hide_blanks(f)
        for l in f.lines:
            if l.tag != " " and l.hidden and l.hidden != "blank":
                line_counts[l.hidden] += 1
        f.added = sum(1 for l in f.lines if l.tag == "+" and not l.hidden)
        f.removed = sum(1 for l in f.lines if l.tag == "-" and not l.hidden)
        if f.added or f.removed:
            shown.append(f)
        else:
            left_out["nothing left after hiding lines"].append(f.path)

    for f in shown:
        used(f.path, a.order)
    order = [parse_spec(s)[0] for s in a.order]
    shown.sort(key=lambda f: next((i for i, o in enumerate(order) if matches(f.path, o)), len(order)))

    print("scope: %s" % scope)
    print("shown: %d files" % len(shown))
    for f in shown:
        print("  %s  +%d -%d" % (f.path, f.added, f.removed))
    if left_out or line_counts:
        print("left out:")
    for why, paths in sorted(left_out.items()):
        print("  %s (%d files): %s" % (why, len(paths), ", ".join(paths)))
    for why, n in line_counts.most_common():
        print("  %s: %d lines in shown files" % (why, n))
    for s in sorted(unused):
        print("warning: %s matched no change" % s)
    if not shown:
        print("nothing left to review")
        return 2

    patch = os.path.join(git("rev-parse", "--absolute-git-dir").strip(), "vibe-review.patch")
    with open(patch, "w", encoding="utf-8", errors="replace") as out:
        for f in shown:
            out.write("\n".join(render(f)) + "\n")
    print("patch: %s" % patch)
    if a.open:
        session = find_session(top, a.session)
        hunk("reload", session, "--", "patch", patch)
        print("session: %s" % session)
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except RuntimeError as e:
        print("error: %s" % e, file=sys.stderr)
        sys.exit(1)
