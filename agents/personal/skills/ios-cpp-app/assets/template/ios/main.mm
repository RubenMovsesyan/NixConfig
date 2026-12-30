#import <UIKit/UIKit.h>

#include "core/tensor.hpp"
#include "coreml/coreml_model.hpp"
#include "gpu/gpu.hpp"
#include "gpu/scale.hpp"
#include "gpu/shader_library.hpp"

#include <string>
#include <vector>

// Starter screen: runs one quick check per block (plain C++ core, Metal, CoreML) on
// whatever device the app is on, shows the result, and NSLogs it so `./ios/run.sh
// --logs` can confirm it without looking at the screen. Replace with the real UI.

namespace {


struct Check {
    std::string name;
    core::Status status;
    std::string detail;
};

Check checkCore() {
    core::Tensor tensor(1, 3, 4, 4);
    tensor.at(0, 2, 1, 3) = 42.0f;
    core::Tensor nhwc = tensor.to(core::Layout::NHWC);
    if (nhwc.at(0, 2, 1, 3) != 42.0f) {
        return {"core", core::Status::error("NCHW -> NHWC lost an element"), ""};
    }

    return {"core", core::Status::success(), "Tensor " + nhwc.shapeString()};
}


Check checkGpu() {
    gpu::Gpu gpu;
    if (!gpu.valid()) {
        return {"metal", core::Status::error("no Metal device"), ""};
    }

    // The metallib is copied into the bundle by build.cpp; there is no default library
    // in a bundle assembled without Xcode, so it is loaded by path.
    NSString* path = [[NSBundle mainBundle] pathForResource:@"kernels" ofType:@"metallib"];
    if (path == nil) {
        return {"metal", core::Status::error("kernels.metallib missing from the bundle"), ""};
    }

    gpu::ShaderLibrary library(gpu);
    core::Status status = library.loadFromFile(path.UTF8String);
    if (!status) {
        return {"metal", status, ""};
    }

    std::vector<f32> data = {1.0f, 2.0f, 3.0f, 4.0f};
    status = gpu::scale(gpu, library, data.data(), static_cast<u32>(data.size()), 3.0f);
    if (!status) {
        return {"metal", status, ""};
    }

    if (data[3] != 12.0f) {
        return {"metal", core::Status::error("scale_f32 returned " + std::to_string(data[3]) + ", expected 12"),
                ""};
    }

    return {"metal", core::Status::success(), gpu.name() + ", scale_f32 ok"};
}


Check checkCoreml() {
    if (!coreml::available()) {
        return {"coreml", core::Status::error("MLModel class not found"), ""};
    }

    // Loading a missing model on purpose: getting MLModel's error back proves the
    // framework is linked and callable without shipping a model yet.
    coreml::Model model;
    core::Status status = model.load("does/not/exist.mlmodelc");
    if (status) {
        return {"coreml", core::Status::error("loading a missing model succeeded"), ""};
    }

    return {"coreml", core::Status::success(), "linked and reachable"};
}
} // namespace


@interface RootViewController : UIViewController
@end

@implementation RootViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor systemBackgroundColor];

    UILabel* title = [[UILabel alloc] init];
    title.text = @"__APP_NAME__";
    title.font = [UIFont systemFontOfSize:34 weight:UIFontWeightBold];

    UIStackView* stack = [[UIStackView alloc] initWithArrangedSubviews:@[ title ]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 12;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:stack];

    UILayoutGuide* safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [stack.topAnchor constraintEqualToAnchor:safe.topAnchor constant:24],
        [stack.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:20],
        [stack.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-20],
    ]];

    for (const Check& check : {checkCore(), checkGpu(), checkCoreml()}) {
        const bool ok = check.status.ok();
        std::string text = check.name + ": " + (ok ? check.detail : check.status.message());
        NSString* line = [NSString stringWithUTF8String:text.c_str()];

        UILabel* label = [[UILabel alloc] init];
        label.text = [NSString stringWithFormat:@"%@ %@", ok ? @"✓" : @"✗", line];
        label.textColor = ok ? [UIColor labelColor] : [UIColor systemRedColor];
        label.numberOfLines = 0;
        [stack addArrangedSubview:label];

        NSLog(@"__APP_NAME__ check %@: %@", ok ? @"ok" : @"FAILED", line);
    }
}


@end

// Scene life cycle, required since the iOS 27 SDK (an app without it is killed at
// launch). No storyboard: Info.plist's UIApplicationSceneManifest names this class, and
// the window is built here by hand.
@interface SceneDelegate : UIResponder <UIWindowSceneDelegate>
@property(strong, nonatomic) UIWindow* window;
@end

@implementation SceneDelegate

- (void)scene:(UIScene*)scene
    willConnectToSession:(UISceneSession*)session
                 options:(UISceneConnectionOptions*)options {
    if (![scene isKindOfClass:[UIWindowScene class]]) {
        return;
    }

    self.window = [[UIWindow alloc] initWithWindowScene:(UIWindowScene*)scene];
    self.window.rootViewController = [[RootViewController alloc] init];
    [self.window makeKeyAndVisible];
}


@end

@interface AppDelegate : UIResponder <UIApplicationDelegate>
@end

@implementation AppDelegate

- (BOOL)application:(UIApplication*)application didFinishLaunchingWithOptions:(NSDictionary*)launchOptions {
    UIDevice* device = [UIDevice currentDevice];
    NSLog(@"__APP_NAME__: launched on %@ (%@ %@)", device.model, device.systemName, device.systemVersion);
    return YES;
}


@end

int main(int argc, char* argv[]) {
    @autoreleasepool {
        return UIApplicationMain(argc, argv, nil, NSStringFromClass([AppDelegate class]));
    }
}
