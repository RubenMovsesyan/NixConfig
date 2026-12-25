# ios-cpp-app — why the template is the way it is

Each item is something that broke or nearly broke.

## Toolchain

- **Full Xcode**, not just Command Line Tools: CLT has clang + SDK but no
  `metal`/`metallib` and no simulators. `xcodebuild -version` failing = this.
- **Apple clang** only. Homebrew LLVM earlier in `PATH` compiles Obj-C++ but can't
  find framework headers (`#import <Metal/Metal.h>`: file not found).

- **The Nix devShell has no compiler** (`mkShellNoCC` in flake.nix), so clang++, xcrun,
  metal and codesign stay Xcode's. Plain `mkShell` puts Nix's clang and xcrun first and
  sets SDKROOT/DEVELOPER_DIR to Nix's macOS SDK: "unable to find sdk:
  'iphonesimulator'", "missing Metal Toolchain".

## build.cpp

- **One build dir per target** (`.build`, `.build-ios`, `.build-ios-device`).
  buildcpp names objects by source path only; a shared dir makes the iOS link pick
  up macOS objects: "building for 'iOS-simulator', but linking in object file built
  for 'macOS'". The target is scanned from argv *before* `Build` is constructed
  because the constructor takes the dir.
- **Separate C++ and Obj-C++ groups on macOS**: `-fobjc-arc` on a `.cpp` is an
  unused-argument warning. On iOS everything is compiled `-x objective-c++`, which
  is harmless.
- **The three iOS flags** — `-target arm64-apple-iosX-simulator`, `-isysroot <sdk>`,
  `-mios-simulator-version-min=X` — must go to `addCompileFlag` *and*
  `addLinkFlag`. Dropping `-simulator` = device build; dropping `-isysroot` = no
  UIKit headers; min version above the installed runtime = installs, won't launch.
  Check with `otool -l <bin> | grep -A3 LC_BUILD_VERSION`: platform 7 = simulator,
  2 = device.
- **Shaders** are a `Command` (metal -> .air -> metallib), not a compile, and need
  `-target air64-apple-iosX[-simulator]` / `air64-apple-macosY` — otherwise they
  default to the SDK version and won't load on an older runtime. The metallib is a
  runtime data file: no default library exists without Xcode, so it is loaded by
  path (bundle resource on iOS, `../shaders/` relative to the test binary on macOS).
  `Command` tasks have no staleness check, so they re-run every build. Harmless.
- `compile_commands.json` is rewritten by whichever target built last.
- **Validate `--target` after constructing `Build`**, never before: the constructor is
  what self-rebuilds when build.cpp changed, so an early check makes the stale binary
  reject a target the new build.cpp adds.
- Generated artifacts that need Python (e.g. a CoreML export) fit best as a plain
  function run before `buildIos`, with its own mtime check, rather than a buildcpp task.

## Info.plist / bundle

- `CFBundleExecutable` must equal the binary filename, or launch fails.
- `LSRequiresIPhoneOS` missing: simctl treats it as a Mac app, refuses install.
- `CFBundleSupportedPlatforms`: build.cpp rewrites it per target with PlistBuddy; the
  wrong value fails install with a misleading error.
- `UILaunchScreen` empty dict is required: without it the app runs letterboxed at a
  legacy size and looks *almost* right. Screenshot pixel size catches it.
- **Scene life cycle is required since the iOS 27 SDK**: without
  `UIApplicationSceneManifest` the app installs, launches and dies at once ("UIScene
  life cycle is required for apps built with this SDK", only in the log). No storyboard:
  the manifest names `SceneDelegate`, which builds the window in
  `scene:willConnectToSession:options:`.

## Simulator

- A device *type* existing isn't a device existing; `run.sh` creates it on demand,
  on the newest installed runtime.
- Address devices by UDID, not name. `simctl boot` on a booted device exits non-zero
  (ignored). `bootstatus -b` blocks until install is possible — `boot` returns early.
- Xcode 27 has no Simulator.app; its window is DeviceHub.app, inside Xcode. `run.sh`
  opens whichever exists. `simctl` itself is unchanged.
- NSLog comes back via `simctl spawn <udid> log stream/show --predicate
  "processImagePath CONTAINS '<App>'"`. stdout / rlog output does not.
- No camera in the simulator at all (zero AVCaptureDevices, Mac camera not bridged).
  Use PHPicker there; seed photos with `xcrun simctl addmedia <udid> img.png`
  (the simulator must be booted first).
- **But `UIImagePickerController isSourceTypeAvailable:Camera` says YES** on the
  simulator (Xcode 26 / iOS 18.6) and presents a black fake camera. Decide "has a
  camera" with `[AVCaptureDevice defaultDeviceWithMediaType:AVMediaTypeVideo] != nil`.
- Camera use needs `NSCameraUsageDescription` in Info.plist or the app is killed on
  first touch. PHPicker needs no photo-library permission (runs out of process).
- Simulator timings are not performance data (CoreML gets no useful GPU).

## Device

- Needs signing: certificate + provisioning profile that list the bundle id and the
  phone. Only Xcode's automatic signing issues them — one-time throwaway project with
  the same bundle id. Developer Mode on the phone (iOS 16+). Free Apple ID = 7-day
  expiry; re-run `install-device.sh`.
- Entitlements are taken from the profile, not hand-written. Expired profiles sign
  fine and then fail to install, so the script filters them out.

## Models

- `models/*` gitignored, `!models/.gitkeep`. Download with a pinned `--revision`
  rather than a submodule: no git-lfs requirement on clone, and `models/` also holds
  generated artifacts (merged/converted weights) that don't belong in a submodule.
- Check what a Hub repo actually contains before promising on-device inference:
  LoRA adapters need their base model; bitsandbytes (`*-bnb-4bit`) is CUDA-only.
