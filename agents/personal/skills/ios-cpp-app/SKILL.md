---
name: ios-cpp-app
description: >-
  Scaffold a new iOS app written in C++ / Obj-C++ with no Xcode project: buildcpp
  build script (macOS unit tests, iOS simulator, iOS device targets), devtools
  and buildcpp submodules, a Nix flake environment loaded by direnv, src/core + Metal + CoreML blocks, a programmatic UIKit
  starter app, simulator run and device signing scripts, and an optional pinned
  Hugging Face model download into a gitignored models/ folder. Verifies the
  result builds, passes tests, and launches in the iOS simulator. Use when the
  user says "new ios app", "set up an ios project", "scaffold an ios app",
  "create a c++ ios app", "start a new iphone
  app", or "bootstrap an ios app with buildcpp".
allowed-tools:
  - exec
  - read
  - write
  - edit
triggers:
  - user
  - model
---

macOS only (needs full Xcode). Files come from `assets/template/` (placeholders `__APP_NAME__`, `__APP_SLUG__`, `__BUNDLE_ID__`);
`scripts/` does the mechanical work. Gotchas and why things are the way they are:
`references/gotchas.md` — read it before changing build.cpp, Info.plist or the scripts.

## Layout

The project follows [cpp-project's conventions](../cpp-project/references/conventions.md): read them before adding
modules, dependencies or targets, and when changing the template. They decide everything that isn't listed here.
Different for iOS:

- `ios/`: the app's entry point, Info.plist and the scripts that run and install it. There is no `src/main.cpp`.
- `src/<module>/`: the same pairs of `.hpp` and `.cpp`, with `.mm` where Apple's frameworks are needed. Shaders are beside
  the module that uses them.
- `tests/`: flat, one macOS program with its own small harness (`test.hpp`).
- `models/`: downloaded or generated weights, ignored by git.
- One build directory for each target, and Xcode's compiler instead of Nix's (see gotchas).

The code layout is that of the [format-cpp](../format-cpp/SKILL.md) skill. `new-project.sh` copies `.clang-format` and
`tools/format` from there. Run `direnv exec <dest> tools/format` after changing C++ or Obj-C++.

## Steps

1. **Ask first** (one batched question): app name (PascalCase, letters/digits),
   destination dir, bundle id, and an optional Hugging Face model repo. Confirm
   before writing anything. Bundle id: suggest `<prefix>.<lowercase name>`, with this
   machine's `my.apple.bundlePrefix` (its "here" value in the `this-machine` skill's
   options.md, `~/.agents/skills/this-machine/options.md`). If that is null, ask for a
   prefix and offer to save it as `my.apple.bundlePrefix = "...";` in
   `~/.config/nixconfig-machine/settings.nix`. Never guess one.
2. If the destination is inside an existing git repo or is non-empty, stop and ask.
3. Scaffold:
   `scripts/new-project.sh <dest> <AppName> <bundle.id> [--hf-model <org/repo>]`
   It checks the toolchain, copies + substitutes the template, `git init`s, adds
   the two submodules, runs `direnv allow`, optionally writes and runs a pinned
   `tools/download_model.sh` (its `hf` comes from the project's flake.nix), and
   bootstraps `./build`. Submodules are always SSH: if that fails, help the user fix
   it, never switch to HTTPS.
4. Verify: `scripts/verify.sh <dest> <scratch>/shot.png`. Every stage must PASS.
   Then **read the screenshot**: title plus three ✓ lines, full-screen (e.g.
   1170x2532 on iPhone 13 Pro — smaller means letterboxed, see gotchas).
5. If a model was downloaded, inspect its config (e.g. `adapter_config.json`,
   `config.json`) and tell the user what it actually is — a LoRA adapter, a
   quantization that cannot run on Apple hardware, a missing base model — and
   note it in the project README's Models section.
6. Show `git status`, then offer the initial commit (don't push; there is no remote).
7. Report: paths, commands (`./build && .build/bin/<slug>_tests`,
   `./build --target ios && ./ios/run.sh`), and anything that failed.

Run commands in the project through its environment: `direnv exec <dest> <command>`.

## Rules

- Never overwrite existing files; `new-project.sh` refuses non-empty dirs — keep it so.
- Fix template bugs in `assets/template/`, not only in the generated project.
- Tools go in the project's flake.nix `packages`, never installed globally. The compiler,
  SDKs and simulator stay Xcode's: keep `mkShellNoCC` (see gotchas).
- Keep `IOS_VERSION` (build.cpp) <= the newest installed simulator runtime.
- Device install needs a one-time Xcode signing bootstrap; `install-device.sh`
  prints the steps — relay them, don't attempt them.
