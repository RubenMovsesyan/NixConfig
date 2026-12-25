# Conflict resolution rubric

Loaded on demand by the `up-to-date` skill when `git merge` reports
conflicts. The governing principle: **a wrong auto-resolution is far more
expensive than an extra question**, because it produces code that compiles,
passes review, and is wrong. When the two sides disagree about *intent*,
you are not confident — you are guessing.

## Enumerate first

    git diff --name-only --diff-filter=U          # conflicted paths
    git log --oneline HEAD..MERGE_HEAD            # what is coming in
    git diff --diff-filter=U                      # the actual hunks

For each conflicted file, read enough of the surrounding code (not just the
hunk) to know what both sides were trying to do. If you cannot state both
intentions in one sentence each, the conflict is not a confident one.

## Safe to auto-resolve

Take these without asking, but report each one with its reasoning:

- **Import / include / use blocks.** Both sides added different imports.
  Union them, preserve the file's existing ordering convention.
- **Non-overlapping additions in a shared hunk.** Both sides appended a
  distinct new item to a list, enum, dict, match arm, test case, or
  registration table, and the items do not interact. Keep both.
- **Formatting-only collisions.** One side reformatted (whitespace, line
  wrapping, trailing commas) while the other made a real change. Keep the
  real change, apply the formatting.
- **Dependency manifests with disjoint additions.** Each side added
  different packages. Union them. If both sides bumped the *same* package
  to different versions, that is NOT safe — ask.
- **Generated / lock files with a known regeneration command.** Do not
  hand-merge. Take either side, then regenerate (`npm install`,
  `cargo generate-lockfile`, `uv lock`, `bazel run //:gazelle`, etc.) and
  say which command you ran.
- **Same rename on both sides.** Both renamed the same symbol identically,
  with one side also touching the body. Keep the rename plus the body change.
- **One side is a pure superset.** The incoming change already contains
  your side verbatim (or vice versa). Take the superset.

## Never auto-resolve — always ask

- **The same logical line changed differently on both sides.** Two
  different values, conditions, thresholds, or expressions. There is no
  textual way to know which is intended.
- **Deleted on one side, modified on the other.** Someone deliberately
  removed code the other side was still developing. Only the author knows.
- **Signature vs call-site divergence.** One side changed a function
  signature, the other added callers using the old one.
- **Control-flow restructuring.** One side extracted, inlined, or reordered
  logic that the other side edited in place.
- **Anything security-, money-, or data-shaped.** Auth checks, permission
  logic, crypto parameters, database migrations, schema definitions,
  retention/deletion logic, pricing.
- **Config values and feature flags.** Timeouts, retries, URLs, credentials,
  environment defaults, on/off switches.
- **Concurrency and lifecycle.** Locking, ordering, init/teardown sequence.
- **Semantic conflicts with no markers.** Git merged cleanly but the
  incoming change renamed or re-typed something your side uses. These do
  not appear in `--diff-filter=U`; they appear as build failures in step 4.
  Report them, do not silently patch them.

When in doubt, ask. "I was not confident" is a fine thing to report.

## Grouping questions

The user should answer a handful of questions, never one per hunk. Cluster
the remaining conflicts, in this order of preference:

1. **Same root cause.** Every conflict stemming from one upstream change
   (a rename, a signature change, a moved module) is ONE question. State
   the upstream change, list the affected sites, propose a uniform answer.
2. **Same subsystem / directory.** Conflicts in one module that need the
   same judgment call.
3. **Same kind of change.** All version bumps together; all config-value
   collisions together; all deleted-vs-modified together.
4. **Genuinely unique.** Ask individually — but only if it did not fit above.

Per group, present: a one-line label, the count and paths, both sides
condensed to the lines that actually differ, and your recommendation with
reasoning. Offer "take mine / take theirs / combine as follows" where those
are real options.

If a group exceeds ~10 sites, show 2–3 representative examples rather than
all of them, and say how many you elided.

If the total exceeds ~5 groups, say so up front and note that aborting and
merging in smaller steps (or merging base into base-forward increments) may
be cheaper than resolving in one pass. Let the user decide — do not abort
unilaterally.

## Applying resolutions

    git checkout --ours  -- <path>     # keep this branch's version wholesale
    git checkout --theirs -- <path>    # keep the incoming version wholesale
    # or edit the file directly for a true combination

Whole-file `--ours` / `--theirs` is only correct when the *entire* file is a
one-sided decision. For mixed files, edit the markers out by hand.

Then, before committing:

    git add <resolved paths>
    git diff --check                                   # whitespace errors
    git grep -nE '^(<{7}|={7}|>{7})' -- .               # leftover markers
    git diff --name-only --diff-filter=U                # must be empty
    git commit --no-edit

Never `git merge --abort` without asking — the user may have already
answered questions whose answers would be thrown away. If they do want to
back out, `git merge --abort` restores the pre-merge state exactly (any
stash you pushed in step 1 still needs popping).
