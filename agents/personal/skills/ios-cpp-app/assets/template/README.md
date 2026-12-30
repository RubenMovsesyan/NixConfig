# __APP_NAME__

iOS app in C++ / Obj-C++, built without Xcode projects: clang++ cross-compiles against the
iPhone SDKs via [buildcpp](https://github.com/RubenMovsesyan/buildcpp), and the `.app` bundle
is assembled by hand.

## Setup

```bash
direnv allow                              # tools from flake.nix, once per checkout
git submodule update --init --recursive   # buildcpp, external/devtools (SSH)
clang++ -std=c++23 build.cpp -o build     # bootstrap, once per checkout
```

`./build` rebuilds itself whenever `build.cpp` changes. `-Debug` / `-Release` and `-j <n>`
are handled by buildcpp. Requires full Xcode (not just the Command Line Tools) — the
`metal` compiler and simulators only ship with Xcode. Everything else (clangd,
clang-format, python3) comes from `flake.nix`, loaded by direnv; without direnv, prefix
commands with `nix develop -c`. Add tools to its `packages`.

## Targets

| Command | Output | Run |
|---|---|---|
| `./build` | `.build/bin/__APP_SLUG___tests` | `.build/bin/__APP_SLUG___tests [filter]` |
| `./build --target ios` | `.build-ios/__APP_NAME__.app` | `./ios/run.sh` |
| `./build --target ios-device` | `.build-ios-device/__APP_NAME__.app` (unsigned) | `./ios/install-device.sh` |

```bash
./ios/run.sh                         # create/boot iPhone 13 Pro, install, launch
./ios/run.sh --logs                  # ...and stream the app's NSLog output
./ios/run.sh --screenshot out.png    # ...and save a screenshot
DEVICE="iPhone 16 Pro" ./ios/run.sh
```

Each target has its own build directory on purpose: buildcpp names object files after their
source path alone, so sharing one makes the iOS link pick up macOS objects.

The simulator has no camera (`AVCaptureDevice` returns nothing; the Mac's camera is not
bridged) — use `PHPicker` there and `xcrun simctl addmedia <udid> photo.png` to seed it.
Simulator timings are not performance data: CoreML gets no useful GPU there.

### Real device

`install-device.sh` finds the connected iPhone, a signing identity and a provisioning profile
covering `__BUNDLE_ID__`, signs and installs over USB. It needs a one-time Xcode
bootstrap (sign in with an Apple ID, enable Developer Mode on the phone, build a throwaway
project with this bundle id once); the script prints the steps when assets are missing. On a
free Apple ID the install expires after 7 days — re-run the script.

## Layout

```
buildcpp/            build system (submodule)
external/devtools/   rlog.h + common.h (submodule)
src/
  core/      plain C++, no Apple headers
    status.hpp          core::Status, the error type every boundary returns
    tensor.hpp/.cpp     dense f32 NCHW/NHWC tensor
  gpu/       Metal
    gpu.hpp/.mm             shared MTLDevice + MTLCommandQueue
    shader_library.hpp/.mm  loads a .metallib, caches pipeline states by kernel name
    scale.hpp/.mm           worked example: dispatches scale_f32 end to end
    kernels.metal           all shaders -> kernels.metallib
  coreml/    CoreML
    coreml_model.hpp/.mm    MLModel wrapper: compile, load, describe, predict
ios/
  main.mm             the app (UIKit, programmatic, no storyboard)
  Info.plist
  run.sh              simulator: create/boot, install, launch
  install-device.sh   device: sign and install
tests/                macOS unit tests (tiny built-in harness, test.hpp)
tools/                format (formats all code), other helper scripts (e.g. a pinned model download)
models/               downloaded/generated, gitignored (.gitkeep only)
build.cpp             the build script
flake.nix, .envrc     tools (Nix devShell, loaded by direnv); the compiler is Xcode's
```

## Conventions

Apple APIs never leak past a `.mm`. Each block exposes a plain-C++ `.hpp` (no `#import`),
keeps its Obj-C objects in a pimpl `Impl` defined in the `.mm`, passes handles across as
`void*` via `(__bridge void*)`, and reports failure as `core::Status` rather than throwing.

New sources go in `CPP_SOURCES` / `OBJCPP_SOURCES` in `build.cpp` (shared by the tests and the
app); new shaders in `SHADER_SOURCES`. New frameworks go in `FRAMEWORKS`. Raise
`IOS_VERSION` only as far as the installed simulator runtime (`xcrun simctl list runtimes`).

## Models

`models/` is gitignored except `.gitkeep`: weights are downloaded or generated, never
committed. Keep the download reproducible with a script under `tools/` pinned to a commit
(e.g. `hf download <repo> --revision <sha> --local-dir models/<name>`).
