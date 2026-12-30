---
name: cpp-project
description: >-
  Create a C++23 project from a description using Ruben's buildcpp build system,
  devtools git submodule, module-oriented source layout, clang tooling, and a
  Nix flake environment loaded by direnv.
  Choose a small CLI, reusable library, native desktop, or GPU project structure
  to fit the work. Use for "create a C++ project", "new C++ project", "scaffold a
  C++ project", "bootstrap a C++ project", or "use my C++ project template".
  For an iOS app, prefer the ios-cpp-app skill when available.
allowed-tools: [read, write, edit, glob, grep, exec]
triggers: [user, model]
---

Create a working starter in the user's established style, adapted to the project description.

1. Read [conventions](references/conventions.md). Resolve the destination, project
   name, purpose, and target platform from the request and current context. Ask only
   for missing choices that materially affect the result; choose minor layout details.
2. State the chosen layout and dependencies briefly, then proceed. Default to C++23,
   clang++ from the project's flake.nix (loaded by direnv), root build.cpp,
   buildcpp/, external/devtools/, and .build/ output.
   For iOS, use ios-cpp-app if available; otherwise apply the Apple guidance in the reference.
3. Inspect destination and ancestor instructions. Never overwrite existing files or
   nest a new repository in an existing repository without explicit authorization.
   A new empty standalone destination gets git init; an explicitly requested in-repo
   component uses its existing git root and correctly rooted submodule paths.
4. Start with assets/template, dotfiles included (.envrc, .gitignore, .clangd). Add the
   code layout from the format-cpp skill, next to this one: copy
   ../format-cpp/assets/clang-format to .clang-format and ../format-cpp/assets/format to
   tools/format (executable). Replace __PROJECT_NAME__ everywhere;
   choose a filesystem-safe binary name. Adapt source modules and targets to the purpose.
   Create only directories and files the starter uses, plus README.md and AGENTS.md
   with the actual architecture, bootstrap/build/run commands, and dependency notes.
5. Add real git submodules for buildcpp and devtools using the reference URLs,
   always over SSH. If SSH fails, help the user fix it; never switch to HTTPS.
   Inspect the checked-out build.hpp before adapting the build: multiple incompatible
   APIs exist. Keep the new repository's gitlinks pinned; do not copy dependencies,
   fabricate .gitmodules, update unrelated submodules, or add an unrequested remote.
6. Build a minimal runnable slice demonstrating the requested purpose, not the full
   product. Use explicit source lists and task dependencies; add platform/GPU code
   and third-party dependencies only when the description needs them.
7. Load the environment: `git add` flake.nix and .envrc (a flake sees only files git
   tracks), then `direnv allow`. Run every build command inside it, with
   `direnv exec . <command>`: no compiler is installed globally. Keep the flake.lock
   this creates. Add tools and libraries to `packages` in flake.nix, never globally.
   Run `direnv exec . tools/format` over the code you wrote.
   Bootstrap and run the build, then smoke-run the executable or an example linking
   the library. Run focused tests for actual starter logic. Check submodule status,
   unresolved placeholders, and ignored outputs. Report any unavailable toolchain,
   network, or credentials accurately; do not claim an unrun platform was verified.
8. Report the destination, chosen structure, exact build/run commands, and verification.
   Leave the initial commit and any push to a separate user request.
