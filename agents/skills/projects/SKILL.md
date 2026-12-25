---
name: projects
description: >
  Setting up and working in programming projects on this NixOS machine:
  starting a Python or Rust project from the system's templates (a new C++
  project: the cpp-project skill), giving
  a project its own compilers and tools (a flake devShell loaded by direnv),
  adding dependencies, and fixing "command not found" for a compiler or
  build tool inside a project. Use whenever a project needs a toolchain.
---

# Projects and their environments

No language toolchain is installed globally on this machine. Each project
brings its own in a `flake.nix` (a **devShell**), and **direnv** loads it
when you `cd` into the folder (the `.envrc` says `use flake`).

## Start a project from a template

A new C++ project of the user's own: use the **cpp-project** skill instead.
It sets up their full layout (buildcpp, submodules, formatting) with its own
`flake.nix` and `.envrc`. The `cpp` template below is only the environment,
e.g. for C++ code that has another build system.

```sh
mkdir ~/Projects/<name> && cd ~/Projects/<name>
nix flake init -t "$NIXCONFIG#cpp"      # or #python, #rust
git init && git add -A                  # a flake only sees git-tracked files
direnv allow                            # trust this .envrc once
```

| Template | Gives |
|---|---|
| `cpp` | C++23 with clang (CC/CXX), clangd, clang-format, clang-tidy, lldb, gdb; cmake/ninja commented out, add if needed |
| `python` | Python from Nix, `uv` for packages (`uv init`, `uv add <pkg>`; `.venv`), ruff, basedpyright |
| `rust` | stable Rust from nixpkgs: cargo, rustc, rust-analyzer, clippy, rustfmt |

## An existing project without a flake

Write a minimal one next to its code:

```nix
{
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
  outputs = { nixpkgs, ... }:
    let
      # Linux and the Mac (Apple Silicon) both get the shell.
      forAll = f: nixpkgs.lib.genAttrs [ "x86_64-linux" "aarch64-darwin" ]
        (system: f nixpkgs.legacyPackages.${system});
    in {
      devShells = forAll (pkgs: {
        default = pkgs.mkShell {
          packages = [ pkgs.nodejs pkgs.pnpm ];   # what the project needs
        };
      });
    };
}
```

plus `echo "use flake" > .envrc && direnv allow`, and `git add flake.nix`
(a flake in a git repo only sees tracked files). If the project's repo
isn't the user's own, ask before adding files to it; to keep them out of
its history, list them in `.git/info/exclude` and load the folder as a
plain path instead: `use flake path:.` in `.envrc`, or
`nix develop path:.`.

## Working inside

- `direnv` reloads when `flake.nix`/`flake.lock` change. Without direnv:
  `nix develop` (a shell) or `nix develop -c <command>`.
- Add a tool: put it in `packages = [ ... ]` of the devShell, save, and
  direnv picks it up.
- Libraries for C/C++ (`openssl`, `sdl3`, ...) go in `packages` too;
  `pkg-config` finds them inside the shell.
- `nix flake update` moves the project to newer packages (`flake.lock`).
- Editors started from the desktop don't see the devShell; Neovim started
  in the project's terminal does.

## Not here

- Don't add compilers to the system config (`$NIXCONFIG`) to make a project
  build: that is what the devShell is for.
- Don't use `rustup`, `pyenv`, `nvm`, `sdkman`: their downloaded binaries
  don't run on NixOS (see the **software** skill).
