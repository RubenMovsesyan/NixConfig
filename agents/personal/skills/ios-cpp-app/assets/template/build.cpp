#include "buildcpp/build.hpp"

#include <vector>

// Three targets from one script, picked with --target:
//
//   ./build                      macOS: the unit tests, .build/bin/__APP_SLUG___tests
//   ./build --target ios         the iOS simulator app, .build-ios/__APP_NAME__.app
//   ./build --target ios-device  the same app for a real iPhone (unsigned; see
//                                ios/install-device.sh)
//
// The app's sources are shared verbatim across all three: plain C++ in src/core, and
// Obj-C++ over frameworks that exist on both macOS and iOS (Metal, CoreML) in src/gpu
// and src/coreml. Only ios/main.mm is iOS-only, and only tests/ is macOS-only.

static const std::string APP_NAME = "__APP_NAME__"; // .app name and CFBundleExecutable
static const std::string TEST_BINARY = "__APP_SLUG___tests";
static const std::string IOS_VERSION = "17.0"; // keep <= the installed simulator runtime

// One build directory per target triple. buildcpp names an object file after its source
// path alone, so a shared directory would hand the iOS link the macOS src/core/tensor.o
// and fail with "building for 'iOS-simulator', but linking in object file built for
// 'macOS'".
static const std::string MACOS_BUILD_DIR = ".build";
static const std::string IOS_BUILD_DIR = ".build-ios";
static const std::string IOS_DEVICE_BUILD_DIR = ".build-ios-device";

// Add new sources here. A .cpp that includes no Apple header goes in CPP_SOURCES; a
// .mm goes in OBJCPP_SOURCES. Both lists are built into the tests and the app.
static const std::vector<std::string> CPP_SOURCES = {
    "src/core/tensor.cpp",
};

static const std::vector<std::string> OBJCPP_SOURCES = {
    "src/gpu/gpu.mm",
    "src/gpu/shader_library.mm",
    "src/gpu/scale.mm",
    "src/coreml/coreml_model.mm",
};

static const std::vector<std::string> SHADER_SOURCES = {
    "src/gpu/kernels.metal",
};

static const std::vector<std::string> FRAMEWORKS = {"Foundation", "Metal", "CoreML"};

static int buildMacos(Build& build);
static int buildIos(Build& build, bool device);

int main(int argc, char** argv) {
    initLog(4096);

    // The target has to be known before Build is constructed, because it picks the build
    // directory. defineArg below only exists so parseArgs does not reject --target.
    std::string target = "macos";
    for (int i = 1; i + 1 < argc; ++i) {
        if (std::string(argv[i]) == "--target") {
            target = argv[i + 1];
        }
    }

    const bool device = target == "ios-device";
    const bool ios = device || target == "ios";

    // Validated only after Build is constructed: the constructor is what rebuilds and
    // re-execs this script when build.cpp changed, so checking first would make a stale
    // binary reject a --target that the current build.cpp already supports.
    Build build(device ? IOS_DEVICE_BUILD_DIR : ios ? IOS_BUILD_DIR : MACOS_BUILD_DIR, "clang++", argc, argv);
    if (target != "macos" && !ios) {
        RLOG(LL_FATAL, "unknown --target \"" + target + "\" (expected macos, ios or ios-device)");
    }

    build.defineArg<std::string>("target");
    build.parseArgs();

    return ios ? buildIos(build, device) : buildMacos(build);
}


// .metal -> .air -> kernels.metallib. Not a clang++ compile, so it is a Command; the
// binary depends on it only to force ordering. The metallib is a data file loaded at
// runtime (gpu::ShaderLibrary::loadFromFile), never linked. `air_target` sets the OS and
// minimum version the shaders are compiled for -- without it they default to the SDK's
// version and refuse to load on an older simulator runtime.
static Task& addShaders(BuildGroup& group, const std::string& sdk, const std::string& air_target,
                        const std::string& out_dir) {
    Command command({"mkdir", "-p", out_dir});
    std::string airs;
    for (const std::string& source : SHADER_SOURCES) {
        const std::string air = out_dir + "/" + std::filesystem::path(source).stem().string() + ".air";
        for (const std::string& part :
             {std::string("&&"), std::string("xcrun"), std::string("-sdk"), sdk, std::string("metal"),
              std::string("-target"), air_target, std::string("-c"), source, std::string("-o"), air}) {
            command.push_back(part);
        }

        airs += " " + air;
    }

    for (const std::string& part :
         {std::string("&&"), std::string("xcrun"), std::string("-sdk"), sdk, std::string("metallib")}) {
        command.push_back(part);
    }

    command.push_back(airs.substr(1));
    command.push_back("-o");
    command.push_back(out_dir + "/kernels.metallib");
    return group.addTask(command);
}


// Two code groups, because the Obj-C++ flags cannot be applied to plain .cpp:
// -fobjc-arc on a .cpp is an "argument unused" warning. A task in one group can still
// depend on a task in another -- the link collects object files across the whole DAG.
static int buildMacos(Build& build) {
    BuildGroup& shader_group = build.addGroup();
    Task& shaders = addShaders(shader_group, "macosx", "air64-apple-macos14.0", MACOS_BUILD_DIR + "/shaders");

    BuildGroup& cpp_group = build.addGroup();
    cpp_group.addCompileFlag("-std=c++23");
    cpp_group.addCompileFlag("-Wall");
    cpp_group.addCompileFlag("-Wextra");
    cpp_group.addInclude(Include<Direct>("src"));
    cpp_group.addInclude(Include<Direct>("external/devtools"));
    for (const std::string& framework : FRAMEWORKS) {
        cpp_group.addLink(Link<Framework>(framework));
    }

    BuildGroup& objcpp_group = build.addGroup();
    for (const char* flag : {"-std=c++23", "-Wall", "-Wextra", "-fobjc-arc", "-x", "objective-c++"}) {
        objcpp_group.addCompileFlag(flag);
    }

    objcpp_group.addInclude(Include<Direct>("src"));
    objcpp_group.addInclude(Include<Direct>("external/devtools"));

    std::vector<Task*> objects;
    for (const std::string& source : CPP_SOURCES) {
        objects.push_back(&cpp_group.addTask(Object(source)));
    }

    for (const std::string& source : OBJCPP_SOURCES) {
        objects.push_back(&objcpp_group.addTask(Object(source)));
    }

    objects.push_back(&cpp_group.addTask(Object("tests/test_main.cpp")));
    objects.push_back(&cpp_group.addTask(Object("tests/test_core.cpp")));
    objects.push_back(&objcpp_group.addTask(Object("tests/test_apple.mm")));

    Task& tests = cpp_group.addTask(Binary(TEST_BINARY));
    for (Task* object : objects) {
        tests.depends_on(*object);
    }

    tests.depends_on(shaders);

    build.build();
    RLOG(LL_INFO, "built " + MACOS_BUILD_DIR + "/bin/" + TEST_BINARY + " -- run it to test");
    return 0;
}


// --- iOS ---------------------------------------------------------------------------
//
// No Xcode project: clang++ cross-compiles against the iPhone SDK and the .app bundle is
// assembled by hand. Three flags carry the build, and each fails differently if wrong:
//
//   -target arm64-apple-ios17.0-simulator   the "-simulator" suffix is what separates a
//                                           simulator build from a device build
//   -isysroot <SDK path>                     or UIKit's headers are not found at all
//   -mios-simulator-version-min              must be <= the installed runtime, or the
//                                           app installs and refuses to launch
//
// All three must reach the link as well as the compiles; buildcpp keeps those separate
// (addCompileFlag vs addLinkFlag), so they are set twice. Simulator builds are not code
// signed, so nothing else is needed. A device build differs only in the SDK, the
// triple's missing "-simulator", and CFBundleSupportedPlatforms -- but it is useless
// until ios/install-device.sh signs it.
static int buildIos(Build& build, bool device) {
    const std::string sdk_name = device ? "iphoneos" : "iphonesimulator";

    CommandOutput sdk = Command({"xcrun", "--sdk", sdk_name, "--show-sdk-path"}).exec();
    if (sdk.exit_code != 0) {
        RLOG(LL_FATAL, "could not find the " + sdk_name + " SDK: " + sdk.stderr_output);
    }

    std::string sdk_path = sdk.stdout_output;
    while (!sdk_path.empty() && (sdk_path.back() == '\n' || sdk_path.back() == ' ')) {
        sdk_path.pop_back();
    }

    const std::string suffix = device ? "" : "-simulator";
    const std::string target = "arm64-apple-ios" + IOS_VERSION + suffix;
    const std::string min_version =
        (device ? "-miphoneos-version-min=" : "-mios-simulator-version-min=") + IOS_VERSION;
    const std::string build_dir = device ? IOS_DEVICE_BUILD_DIR : IOS_BUILD_DIR;
    const std::string app_dir = build_dir + "/" + APP_NAME + ".app";

    BuildGroup& shader_group = build.addGroup();
    Task& shaders =
        addShaders(shader_group, sdk_name, "air64-apple-ios" + IOS_VERSION + suffix, build_dir + "/shaders");

    // One group: every file here is compiled as Obj-C++, plain .cpp included, which is
    // harmless -- the -fobjc-arc warning only fires when the language is C++.
    BuildGroup& ios_group = build.addGroup();
    for (const std::string& flag :
         {std::string("-std=c++23"), std::string("-Wall"), std::string("-Wextra"), std::string("-fobjc-arc"),
          std::string("-x"), std::string("objective-c++"), std::string("-target"), target,
          std::string("-isysroot"), sdk_path, min_version}) {
        ios_group.addCompileFlag(flag);
    }

    for (const std::string& flag :
         {std::string("-target"), target, std::string("-isysroot"), sdk_path, min_version}) {
        ios_group.addLinkFlag(flag);
    }

    ios_group.addInclude(Include<Direct>("src"));
    ios_group.addInclude(Include<Direct>("external/devtools"));

    ios_group.addLink(Link<Framework>("UIKit"));
    for (const std::string& framework : FRAMEWORKS) {
        ios_group.addLink(Link<Framework>(framework));
    }

    Task& binary = ios_group.addTask(Binary(APP_NAME));
    binary.depends_on(ios_group.addTask(Object("ios/main.mm")));
    for (const std::vector<std::string>* sources : {&CPP_SOURCES, &OBJCPP_SOURCES}) {
        for (const std::string& source : *sources) {
            binary.depends_on(ios_group.addTask(Object(source)));
        }
    }

    // CFBundleExecutable in Info.plist must match the binary's name. The metallib goes
    // in as a bundle resource, which is what pathForResource:ofType: finds.
    Task& bundle = ios_group.addTask(Command({
        "mkdir",
        "-p",
        app_dir,
        "&&",
        "cp",
        build_dir + "/bin/" + APP_NAME,
        app_dir + "/" + APP_NAME,
        "&&",
        "cp",
        "ios/Info.plist",
        app_dir + "/Info.plist",
        "&&",
        "cp",
        build_dir + "/shaders/kernels.metallib",
        app_dir + "/kernels.metallib",
        "&&",
        // One Info.plist for both; only the platform value differs, and shipping the
        // wrong one makes the install fail with a misleading error.
        "/usr/libexec/PlistBuddy",
        "-c",
        std::string("\"Set :CFBundleSupportedPlatforms:0 ") + (device ? "iPhoneOS" : "iPhoneSimulator") + "\"",
        app_dir + "/Info.plist",
    }));
    bundle.depends_on(binary);
    bundle.depends_on(shaders);

    build.build();

    RLOG(LL_INFO, "bundled " + app_dir);
    if (device) {
        RLOG(LL_INFO, "unsigned -- run ./ios/install-device.sh to sign and install it");
    } else {
        RLOG(LL_INFO, "run ./ios/run.sh to launch it in the simulator");
    }

    return 0;
}
