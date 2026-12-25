---
name: research-branch
description: >-
  Turn an exploratory git branch into something worth keeping. Three jobs: convert
  research into a feature (a clean branch built from what the experiments taught,
  without the dead ends), extract chosen commits onto a clean branch, or split a
  messy linear history into one branch per topic. Works on any branch; keeps a backup
  and asks before rewriting history. Use for "turn this research into a feature",
  "convert this branch to a feature", "make this experiment PR-ready", "extract the
  good commits", "promote this to a dev branch", "split this branch", or "reorganize
  this branch's history".
---

# research-branch

| Job | Use when | The research branch |
|---|---|---|
| **convert** | the *result* matters, not the commits: dead ends, rewrites, hacks on the way | unchanged |
| **extract** | some commits are already good as they are | unchanged |
| **split** | all of it stays, but the history is a tangle | rewritten, with a backup |

If the request doesn't say which, recommend one from what the history looks like.

## Always

1. `git status --porcelain`: with uncommitted changes, stop and ask to commit or
   stash them.
2. Find the base: the branch the work will merge into (the PR's target, else
   `origin/HEAD`, `main`, `master`), never the branch's own upstream. Then
   `FORK=$(git merge-base HEAD <base>)`. Say which base you took.
3. Read the work, not only its messages: `git log --reverse --stat $FORK..HEAD`, and
   `git show` where the message doesn't say enough.
4. Show the plan and wait for the go-ahead before creating or rewriting anything.
5. Branch names: follow the repository's own pattern (`git branch -a`), and let the
   user change the name.
6. Never push. Give the command instead. Never delete the research branch or a backup.
7. A cherry-pick conflict: stop, say which commit and files, and propose a resolution.

## convert: research into a feature

1. **What we learned.** From the history, the final code, notes in the repository and
   this conversation, list briefly: what works and stays; what was tried and dropped,
   and why; what is still a hack or unproven. Ask the user to correct it: they know
   things the diff doesn't say.
2. **What the feature is.** Agree on its scope in a sentence or two, what is left
   behind, and what has to be done properly now (error handling, tests, names,
   hard-coded values, debug output).
3. **Build it on a clean branch** from the current base, not from the research branch:
   `git switch -c <feature> <base>`. For each part that stays:
   - already good: take its final version, `git restore --source=<research> -- <path>`
     (check first that the base hasn't changed that file since the fork:
     `git diff --stat $FORK <base> -- <path>`; if it has, merge by hand)
   - a hack: write it again, using the research code as reference
4. **Commit in steps a reviewer can follow**, each one building. Put the reasons that
   came from the research in the messages ("X instead of Y: Y was slower on ..."), so
   the knowledge isn't lost with the branch.
5. **Check it.** Run the project's tests and build. Then read
   `git diff <feature> <research>`: everything still in there must have been left
   behind on purpose. Tell the user what was.

## extract: chosen commits onto a clean branch

1. List the commits, oldest first, each with your suggestion (take or leave) and a
   few words why. Point out commits that need an earlier one to work.
2. The user picks. Then:
   `git switch -c <new> <base> && git cherry-pick <commits, oldest first>`
3. Run the project's tests and build on the new branch.

## split: one branch per topic

1. Group the commits by purpose, whatever their prefixes say: a change, its refactor
   and its tests belong together. Show the groups with their commits; let the user
   rename, move, merge or drop them. Name the commits a dropped group loses.
2. Keep the original: `git branch backup/<branch>-<YYYY-MM-DD> <branch>`.
3. Build the new history beside the old one. The branch itself isn't touched yet:

   ```sh
   git switch -c <branch>-split $FORK
   # for each group, in order:
   git switch -c <branch>-<topic>
   git cherry-pick <its commits, oldest first>
   git switch <branch>-split && git merge --no-ff <branch>-<topic>
   ```

   Dashes, not slashes, after the branch name: git can't have both `a` and `a/b`.
4. Compare: `git diff backup/<...> <branch>-split` must be empty, or show only what
   dropped groups contained. Otherwise something was lost: find it before going on.
5. Show `git log --graph --oneline $FORK..<branch>-split`. With the user's OK:
   `git switch <branch> && git reset --hard <branch>-split && git branch -d <branch>-split`

## Report

The new branches and commits, test results, what was left behind, how to go back
(split: `git reset --hard backup/<...>`), and the push command: after a split of a
branch that was already pushed, `git push --force-with-lease`.
