---
name: format-cpp
description: >-
  Give a C++ or Obj-C++ project the user's own code layout: 115 columns, braces
  on every block, blank lines after blocks and between functions, and grouped
  includes. Installs .clang-format and tools/format in the project, formats all
  of its own files and proves that the code still does the same. Use for "format
  this project", "format it my way", "use my C++ style", "make this code
  readable like my other projects", "set up formatting", or when a project has
  this tools/format and its C++ was changed.
---

# The user's C++ layout

Two files do all of it: [clang-format](assets/clang-format) (becomes `.clang-format`) and [format](assets/format)
(becomes `tools/format`). The script runs clang-format, then does what clang-format can't. **Never format with
clang-format alone, or by hand.**

If the project already has this `tools/format`, just run it after changing C++. The rest is for setting it up.

## What it looks like

- 4 spaces, 115 columns, `{` on the same line, `T* x`, `public:` at the level of `class`, no indent in namespaces.
- Every `if` and loop has braces. No function, lambda or block on a single line.
- 1 blank line after a block that ended, unless `else`, `catch` or another `}` follows.
- 2 blank lines after `namespace x {`, after `} // namespace x`, and in `.cpp`/`.mm` files between functions, also
  between methods written inside a class. None before `} // namespace x`.
- Includes in three groups with 1 blank line between them, each alphabetical: devtools (`common.h`, `rlog.h`), the
  project's own headers, everything else (libraries, std and system together). `#import` lines stay where they are.

It changes the layout only. Names, comments' words and the order of a class's members stay, unless the user asks.

## Setting it up

1. **Look first.** Read the project's `AGENTS.md`/`CLAUDE.md` and any `.clang-format` or format script it has. If the
   project isn't only the user's, or has a style that others chose, ask before replacing it.
2. **Keep the change apart.** With uncommitted work in the tree, ask what to do with it: a reformat on top hides it.
   Formatting gets a commit of its own, if the user wants commits.
3. **Copy** the two files, keep `tools/format` executable. clang-format must be 20 or newer: get it from the project's
   environment (`clang-tools` in `flake.nix`), and run everything there (`direnv exec . tools/format`).
4. **Set the constants** at the top of `tools/format`:
   - `EXCLUDE`: code copied from elsewhere, and generated files that git tracks. Submodules are left out already.
   - `GENERATED_HEADERS`: own headers that only exist after a build. Otherwise they are sorted as libraries.
   - `FIRST_HEADERS`: change it if the project has another basic header that must come first.
5. **Build and test before**, and keep the object files for step 7.
6. **Run it**, then `tools/format --check`: it must find nothing. Read a part of the diff: a header, a `.cpp` with a class
   in it, a test, and long calls and tables. Order that matters (a header that needs another one before it) belongs in the
   header itself: let it include what it uses.
7. **Prove that nothing changed.** Build with no new warnings and run all tests. Then compare the object files with
   those from before. Differences that are fine, and how to rule them out by compiling old and new again:
   - line numbers in `assert` and test macros: `-D__LINE__=0 '-D__builtin_LINE()=0' -Wno-builtin-macro-redefined`
   - templates in another order, because the includes moved: apply only `order_includes()` to the old files
   - the spaces in the text of a condition that a macro prints
   - debug information (`-g`): leave it out

   Any other difference is a bug. Find it before going on.
8. **Tell the next one:** in the project's `AGENTS.md`, say to run `tools/format` after changing C++, and never
   clang-format alone. If docs refer to lines or hashes of the sources, update those as the project says.

## Changing the style

The files in `assets/` are the only original. `cpp-project` and `ios-cpp-app` copy them into new projects; projects that
exist keep their copy until somebody copies it again (their constants from step 4 stay). Before changing a rule, run the
new script on a project that is already formatted, and show the user what it changes there.
