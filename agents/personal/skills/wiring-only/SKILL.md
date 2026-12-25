---
name: wiring-only
description: >-
  Write only the wiring for code the user describes — never the
  implementation. Produces types, headers, class and interface
  declarations, member variables, function signatures, build and module
  glue (CMake entries, includes, imports, exports), and straight-line
  plumbing such as constructor member-init, dependency injection, and
  registration calls — while every body containing real behavior is left
  empty with a TODO. Language-agnostic; C++ headers are the common case.
  Asks before guessing any design decision, verifies the scaffolding
  compiles or typechecks, and discloses every body it wrote and every
  TODO it left. Binds only the single request it is invoked on, so
  implementation work can resume in the very next message. Use when the
  user says "just the wiring", "wiring only", "only write the wiring",
  "wire it up, don't implement it", "stub this out", "stub it out",
  "just the stubs", "leave the bodies empty", "scaffold this",
  "scaffold the class", or "set up the structure".
allowed-tools:
  - read
  - write
  - edit
  - grep
  - glob
  - exec
triggers:
  - user
  - model
---

Write the structure, never the behavior. The user implements; you make the
place for it to go.

**Scope: this request only.** The no-implementation rule binds the single
request that invoked this skill and nothing after it. Once the wiring is
delivered, the skill is spent. If the next message asks you to implement
any of it, that is an ordinary request — honor it in full, at once, and do
not re-apply this restriction, re-stub anything, or ask whether the user
really wants the bodies filled in.

## 1. Restate before writing

Describe back the exact surface you intend to create — files, types,
members, signatures — as a compact list. **Ask about every design decision
you would otherwise guess**: container choice, ownership and lifetime,
sync vs async, error type, value vs reference, threading. Batch the
questions. Write nothing until they are answered.

Before restating, read the files you will create or touch and their
siblings in the same directory. Adopt their local conventions — constant
and enum style (`kFoo`, `enum class`), naming, error type, include
ordering — and restate *in those terms*. These are not design decisions to
ask about; they are facts to read out of the codebase and conform to
silently.

## 2. Write the wiring

Read `references/boundary.md` for the rubric and the per-language stub
forms. Underneath it:

- **Structure is yours** — declarations, types, members, signatures,
  includes/imports, build entries, export lists.
- **Plumbing is yours** — constructor member-init, DI, registration,
  trivial accessors. Straight-line only.
- **Behavior is theirs** — anything with a decision in it. Empty body, a
  `TODO:` naming what belongs there, and the minimum return the compiler
  demands (`return {};`, `return nullptr`).

Match the surrounding file's style, naming, and error conventions. Editing
existing files is fine — add the declaration, leave the body alone.

**Never fill in a TODO because it looks obvious.** That is the whole skill.

## 3. Verify it builds

Find the project's build or typecheck command (`AGENTS.md`, `build.cpp` (buildcpp),
`CMakeLists.txt`, `Makefile`, `package.json`, `pyproject.toml`, `Cargo.toml`, bazel targets)
and run it, in the project's environment if it has one (`.envrc` or `flake.nix`:
`direnv exec . <command>`, else `nix develop -c <command>`). Iterate until the scaffolding is clean. Fix **wiring** errors
only — if an error can only be resolved by writing real logic, stop and say
so. If no build command is discoverable, say that instead of guessing one.

## 4. Disclose

Tersely list: every body you wrote that contains a real statement and why
it counts as plumbing; every TODO you left, by `file:line`; every decision
you made instead of asking about.
