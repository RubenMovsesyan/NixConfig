# Project conventions

## Layout

Default tree (omit optional entries until needed):

```text
flake.nix                   # compiler and tools (Nix devShell)
flake.lock                  # their exact versions; tracked
.envrc                      # `use flake`: direnv loads the devShell
build.cpp                   # executable build recipe
buildcpp/                   # git submodule
external/devtools/          # git submodule
external/<dependency>/      # only required dependencies
src/main.cpp                # thin app entry point
src/<module>/<module>.hpp   # declarations beside implementation
src/<module>/<module>.cpp
tests/<module>/             # focused behavior tests, when logic exists
tools/format                # formats all C++; other support scripts beside it
resources/                  # runtime resources, when needed
README.md
AGENTS.md
.clang-format
.clangd
.gitignore
.build/                     # generated, ignored
```

Use domain names from the project description. A tiny CLI may need only main.cpp;
do not create empty core/gpu/ui folders. For a library with a real public API, use
src/core/include/<project>/ and src/core/src/, plus an example executable. Platform
frontends live in src/platform/<platform>/ when there is a useful boundary.
Portable code should not include Apple headers. Keep a library's main() in examples/
or a frontend rather than in the library. No CMake, Make, Xcode project, package
manager, GPU backend, model downloader, or GUI framework by default; use another
build system when the user requests it. Dependency-internal builds may use CMake.

## Submodules

Default URLs and paths:

```sh
git submodule add git@github.com:RubenMovsesyan/buildcpp.git buildcpp
git submodule add git@github.com:RubenMovsesyan/devtools.git external/devtools
git submodule update --init --recursive
```

Run these in the new standalone repo. For a component in an existing repo, operate
from the existing git root and prefix paths with the component directory. Preserve
existing conventions, including external/buildcpp when already established.
Always use the SSH URLs. If SSH fails, stop there and help the user fix it (check
`ssh -T git@github.com`, the key, the agent), then retry; never fall back to HTTPS.
Gitlinks record the exact selected commits; inspect `git submodule status --recursive`
and `git diff --cached --submodule` rather than leaving dependencies as copied folders.
The submodule commands stage metadata/gitlinks; they do not authorize a commit.

Optional observed dependencies: Eigen at https://gitlab.com/libeigen/eigen.git,
stb at https://github.com/nothings/stb.git, and nlohmann/json at
https://github.com/nlohmann/json.git. Never add all of them by default.

## Environment

- flake.nix (from assets/template) gives the project clang, clangd, clang-format,
  clang-tidy and lldb (plus gdb on Linux), the same on Linux and macOS. .envrc says
  `use flake`, so direnv loads it on entering the folder.
- `git add flake.nix .envrc`, then `direnv allow` once. direnv reloads when
  flake.nix or flake.lock change. Commands run by an agent or a script:
  `direnv exec . ./build`. Without direnv: `nix develop -c ./build`.
- C/C++ libraries from Nix go in `packages` (add pkg-config to find them); submodules
  are for dependencies built from source.
- Inside an existing repository that already has an environment, extend that one
  instead of adding a second flake.nix.
- README.md says how to enter the environment: `direnv allow`.

## Build and coding style

- Bootstrap: `clang++ -std=c++23 build.cpp -o build`; build: `./build`;
  executable: `.build/bin/<project>`. Confirm these against the selected build.hpp.
- The included starter uses the Build/BuildGroup/Task API of the current buildcpp:
  Build with argc/argv, addGroup, Object, Binary, depends_on,
  Include<Direct>, and build(). Older buildcpp copies use other,
  incompatible APIs; don't mix them.
- Current examples self-rebuild build.cpp and emit compile_commands.json. Inspect
  the selected implementation before documenting flags, output paths, export behavior,
  or header dependency tracking. Do not assume a mode flag exists from another version.
- Give build inputs explicit task edges. Separate compilation groups when language
  flags differ; link all needed objects, including objects from other groups.
- Library targets can use Library(name, Linkage::Static) where supported. Check how
  that revision traverses library task dependencies before linking an archive;
  separate library and frontend Build stages avoid pulling archive objects twice.
- Check whether included-header changes invalidate objects in that revision. When
  they do not, implement a focused invalidation step or document a clean rebuild;
  do not add a workaround to a version that already handles it.
- C++23, clang++, -Wall and -Wextra for first-party code. Match host/platform flags;
  do not force libc++ on Linux, -march=native for cross-compilation, or suppress
  third-party warnings globally. Add strict -Werror only if justified.
- Headers use .hpp and implementations .cpp; adjacent paired files are the default.
  Add src to include paths and include modules by path, e.g. <texture/texture.hpp>.
- devtools provides common.h aliases (u8/u32/i32/f32/f64/usize), rlog.h, attr.h.
  Use them when useful. If using rlog in the app, define RLOG_IMPLEMENTATION in
  exactly one app translation unit and call the checked-out API's initLog. The
  separate build executable has its own implementation in build.hpp.
- Formatting: .clang-format and tools/format from the [format-cpp](../../format-cpp/SKILL.md)
  skill, which describes the layout. Run tools/format after changing C++, never
  clang-format alone. AGENTS.md of the new project says so.
- Ignore build, build.dSYM/, .build/, .cache/, .direnv/, compile_commands.json. Add only
  applicable generated-output directories; keep downloaded models and local venvs
  untracked. Document reproducible downloads rather than committing large artifacts.

## Apple and GPU variants

Inside the Nix devShell, plain `xcrun` is Nix's own, and SDKROOT/DEVELOPER_DIR point
at Nix's macOS SDK: it finds neither the Metal toolchain nor the iOS SDKs. Run
Apple's tools (metal, metallib, simctl, codesign, SDK paths) from Xcode instead, in
build.cpp and scripts too (tested December 2026):
`env -u SDKROOT -u DEVELOPER_DIR /usr/bin/xcrun -sdk macosx metal ...`

Use .mm for Obj-C++ bridges with C++ declarations in .hpp. Apply -fobjc-arc only
to Obj-C++ compilation groups. Link only required frameworks via Link<Framework>.
Keep .metal beside its owning module; compile with xcrun metal to .air and then
metallib. Model shaders as task dependencies and load/bundle the runtime metallib.
For native macOS apps use src/app or src/platform/macos and add a bundle only when
the requested app needs one. Do not copy another project's app-specific frameworks.

Prefer the existing ios-cpp-app skill for iOS. It follows the layout above and lists where it differs. If unavailable, use ios/main.mm and
ios/Info.plist, a portable src/core, separate .build/, .build-ios/, and
.build-ios-device/ output, and SDK/target/deployment flags on compilation AND linking.
Discover installed SDKs/runtimes instead of hardcoding a host architecture or simulator.
Simulator and device objects must never share an output directory. Signing/installing
on a device is separate from scaffolding. Add Metal, CoreML, models/, or export tools
only when the project needs them.

## Acceptance

The scaffold is done when the actual build recipe bootstraps, the chosen target builds,
its starter runs (or a consumer links and runs against a library), required submodules
are initialized gitlinks, placeholders are gone, and generated outputs are ignored.
README and AGENTS.md must describe the generated result, not a larger future design.
Record unverified targets and exact blockers. Stop after this starter is proven.
