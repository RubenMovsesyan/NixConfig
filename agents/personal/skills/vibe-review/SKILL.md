---
name: vibe-review
description: >-
  Review code changes with the user in Hunk, the terminal diff viewer: load only
  the changes that matter into the Hunk pane they already have open (no doc
  comments, docs, imports, wiring, tests, lock or generated files), explain
  non-obvious logic and ask questions as short comments inside Hunk, then pick up
  the user's answers from there. Use only when the user asks: "vibe review",
  "review this in hunk", "put this in hunk", "show me the changes in hunk", "review
  my changes with me", "walk me through this branch", or, during such a review, "I
  left comments", "check hunk", "done".
---

# vibe-review

The user reads the diff in Hunk and answers there. Your job: put only the
important changes in front of them, and say only what they can't see themselves.

Run only when asked, never on your own after coding.

`scripts/review.py` does the mechanical part (its `--help` lists every option).
If python3 is missing: `nix shell nixpkgs#python3 -c scripts/review.py ...`.
Run it inside the repository being reviewed. For Hunk's own commands:
`hunk skill show`. Never start `hunk` yourself: it is the user's window.

## 1. Agree on what to review

- **Scope.** Take it from the conversation when it's clear. The default is the
  uncommitted changes, or the branch since it left its base if there are none;
  `--base <ref>` reviews the branch and the uncommitted changes together.
- **All at once or in parts.** Small change: all at once. Several topics or a lot
  of logic: propose the parts in one short message (a name and its files each) and
  let the user choose. Load a part with `--only <path>`.

## 2. Trim the diff

Run `scripts/review.py`. It writes the trimmed patch, prints its path, and
reports what it left out. It already hides:

- tests, docs, lock files, generated and binary files, submodule bumps
- comment blocks and doc comments (single-line comments stay)
- imports/includes, forward declarations, formatting-only changes

Read the patch, then hide the wiring only you can recognise, with
`--hide <path>` or `--hide <path>:<from>-<to>` (line numbers in the new file):

- build file entries, registration calls, dependency passing, constructor plumbing
- trivial getters/setters, pure renames and moves

Keep interfaces: new or changed declarations in headers, public types and
functions. Keep all real logic, whatever file it is in (a build script or a
constructor can hold some). **Not sure: show it.** If the user asks for something
hidden (tests, docs), use `--show <path>` or `--show <path>:<from>-<to>`.

Put the files in reading order with repeated `--order <path>`: interfaces first,
then core logic, then its callers.

## 3. Load it into the user's Hunk

Same command with all the options, plus `--open`. It finds the Hunk window open
in this repository, replaces its contents, and prints the session id.

- No window: ask the user to run `hunk diff` in a pane in this directory. Wait.
- Several: ask which one, then pass `--session <id>`.

At the start of a new review, first remove what is left of the last one: your old
comments, and every thread that is settled (see step 6), the user's notes in it
included. Once a note is understood there is no reason to keep it, so don't ask.
Handle a user note you haven't answered yet before removing it.

`hunk session comment clear <id> --yes` removes only your comments, and refuses
while a user's note hangs on one. Then remove the thread note by note, replies
before what they reply to: `hunk session comment rm <id> <noteId>`
(`comment list <id> --type all --json` has the ids and each `parentId`).

## 4. Comment in Hunk

Read the code before explaining it: follow what it does, don't trust its names or
comments. Then add comments in one batch, on lines visible in the patch:

```sh
hunk session comment apply <id> --stdin --focus <<'JSON'
{"comments": [
  {"filePath": "src/a.cpp", "newLine": 42, "summary": "Holds the lock across the callback, so callers can't re-enter."},
  {"filePath": "src/a.cpp", "newLine": 57, "summary": "Question: drop the oldest entry when full, or reject the new one?"}
]}
JSON
```

- **Only non-obvious logic**: why it is done this way, a hidden assumption, a
  cryptic name decoded, a surprising edge case. Most changes get no comment.
- **One or two sentences.** No restating the line, no praise.
- **Questions go here too**, starting with "Question:", next to the code they are
  about, when you need a decision. A likely bug: say so as a question.

Use the session id, not `--repo`: a loaded patch has no repository to match.

## 5. Tell the user in chat

Two or three lines: what is loaded, how many comments and questions, and what was
hidden, e.g. "Hidden: 3 test files, 12 import lines, 2 build entries". Name
anything hidden that they might want to see. They answer in Hunk (`c` on a line
adds a note) and should keep it open: the notes live in that window. Then stop
and wait.

## 6. Pick up the answers

When the user comes back:

1. `hunk session comment list <id> --type user --json`. Find the id again with
   `scripts/review.py --session-only` if needed. No notes: say so, ask.
2. Handle each note not handled before:
   - an answer to your question, or a request: make that change, no more
   - a question: answer it in Hunk
   - unclear, or much bigger than it sounds: ask before changing code
3. Reply to each, in a few words ("Done: rejects when full"):
   `hunk session comment add <id> --reply-to <noteId> --summary "..."`
4. If code changed: run the project's checks, then steps 2 and 3 again so Hunk
   shows the new code. Line numbers have moved: work out `--hide` ranges anew.
5. A thread is settled when its change is made or its question answered, and the
   user has come back since your reply (so they could read it) without adding to
   it. Remove settled threads, the user's notes included.
6. In chat: what changed, check results, what is still open. In parts: offer the
   next one.

Never commit as part of a review.
