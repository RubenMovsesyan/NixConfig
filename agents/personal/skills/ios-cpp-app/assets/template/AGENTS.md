# __APP_NAME__

C++ / Obj-C++ iOS app, no Xcode project. See README.md for layout and conventions.

## Commands

- Build + test (macOS): `./build && .build/bin/__APP_SLUG___tests`
- Simulator: `./build --target ios && ./ios/run.sh` (`--logs`, `--screenshot <file>`)
- Device: `./build --target ios-device && ./ios/install-device.sh`
- Environment: `direnv exec . <command>` (tools from flake.nix; the compiler is Xcode's)
- First checkout: `direnv allow && git submodule update --init --recursive && clang++ -std=c++23 build.cpp -o build`

## Rules

- Apple headers only in `.mm`; `.hpp` stays plain C++ (pimpl `Impl`, `void*` handles, `core::Status` errors).
- Run `direnv exec . tools/format` after changing C++ or Obj-C++, never clang-format alone.
- Register every new source in `build.cpp` (`CPP_SOURCES` / `OBJCPP_SOURCES` / `SHADER_SOURCES`).
- Verify UI changes in the simulator: `./ios/run.sh --screenshot` and read the image; check NSLog output via `--logs`.
- `IOS_VERSION` in build.cpp must stay <= the installed simulator runtime.
- New tools go in flake.nix `packages`, never installed globally; keep `mkShellNoCC`.
- Never commit `models/` contents; it is gitignored except `.gitkeep`.
