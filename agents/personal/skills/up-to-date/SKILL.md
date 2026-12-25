---
name: up-to-date
description: >-
  Bring the current git branch up to date by fetching the base branch
  (detected, or the one the user names) and merging it in — resolving merge
  conflicts it is confident about from surrounding context, and grouping
  the genuinely ambiguous ones by category so the user answers a few
  batched questions instead of one per hunk. Asks before stashing a
  dirty working tree, commits the merge, then runs the repo's build/test
  command to verify. Never pushes. Use when the user says "up to date",
  "get this branch up to date", "update my branch", "merge main into
  this branch", "merge in main", "pull in latest main", "sync with
  main", "rebase onto main" (this skill merges rather than rebases),
  "catch up with develop", or "my branch is behind main".
allowed-tools:
  - exec
  - read
  - edit
  - grep
  - glob
triggers:
  - user
  - model
---

Merge the latest base branch into the current branch, resolving what you
genuinely understand and batching the rest back to the user.

## 1. State

    ~/.agents/skills/up-to-date/scripts/merge-state.sh [base]

Prints `KEY=VALUE`: `CURRENT_BRANCH`, `BASE`, `BASE_REF`, `FETCHED`,
`DIRTY`, `BEHIND`, `AHEAD`, `MERGE_IN_PROGRESS`. Without an argument the base is
the remote's default branch. Say which base it is; `BASE_EXISTS=0`: ask.

- `FETCHED=0` — the fetch failed, so the base may be old: say so and ask
  whether to go on.
- `MERGE_IN_PROGRESS=1` — a merge was already started: ask, don't start another.

- Already on the base branch, or `BEHIND=0` — say so and stop.
- `DIRTY=1` — list the dirty files and **ask**: stash and continue, or
  abort. Never decide this yourself. If stashing, `git stash push -u`
  and pop after the merge, surfacing pop conflicts separately.

## 2. Merge

    git merge --no-edit <BASE_REF>

Clean merge, skip to step 4.

## 3. Conflicts

Read `references/conflicts.md` before touching a single marker. In short:

1. `git diff --name-only --diff-filter=U` to enumerate.
2. Auto-resolve only conflicts that clear the confidence bar in the
   reference — read enough surrounding code to know both sides' intent.
3. Group what remains by category (same file, same subsystem, same kind
   of change) and ask **one question per group**, showing both sides.
   Never one question per hunk.
4. Apply answers, `git add` resolved paths, grep the tree for leftover
   conflict markers, then `git commit --no-edit`.

Never `git merge --abort` without asking.

## 4. Verify

Detect the repo's build/test command (`AGENTS.md`, `README`, `Makefile`,
`package.json`, `pyproject.toml`, `Cargo.toml`, `build.cpp`, bazel targets) and run the
cheapest meaningful one, in the project's environment if it has one (`.envrc`
or `flake.nix`: `direnv exec . <command>`, else `nix develop -c <command>`). Report failures with `file:line`; do **not** fix
them unless asked. If nothing is discoverable, say so.

## 5. Report

One block: branch, base, commits merged, conflicts auto-resolved with
one-line reasoning each, conflicts you asked about, verification result.
**Never push** — surface the push command instead.
