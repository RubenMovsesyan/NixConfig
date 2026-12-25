#import <Metal/Metal.h>

#include "gpu/shader_library.hpp"

#include <unordered_map>

namespace gpu {

struct ShaderLibrary::Impl {
    Gpu*                                                        gpu = nullptr;
    id<MTLLibrary>                                              library = nil;
    std::unordered_map<std::string, id<MTLComputePipelineState>> pipelines;
};

ShaderLibrary::ShaderLibrary(Gpu& gpu) : impl_(new Impl) {
    impl_->gpu = &gpu;
}

ShaderLibrary::~ShaderLibrary() {
    delete impl_;
}

bool ShaderLibrary::loaded() const {
    return impl_->library != nil;
}

core::Status ShaderLibrary::loadFromFile(const std::string& path) {
    if (!impl_->gpu->valid()) {
        return core::Status::error("no metal device");
    }

    id<MTLDevice> device = (__bridge id<MTLDevice>)impl_->gpu->device();
    NSError*      error = nil;
    NSString*     ns_path = [NSString stringWithUTF8String:path.c_str()];

    impl_->library = [device newLibraryWithURL:[NSURL fileURLWithPath:ns_path] error:&error];
    if (impl_->library == nil) {
        return core::Status::error("failed to load metallib \"" + path + "\": " + std::string(error.localizedDescription.UTF8String));
    }

    impl_->pipelines.clear();
    return core::Status::success();
}

core::Status ShaderLibrary::pipeline(const std::string& kernel_name, void** out_pipeline) {
    if (!loaded()) {
        return core::Status::error("shader library not loaded");
    }

    auto cached = impl_->pipelines.find(kernel_name);
    if (cached != impl_->pipelines.end()) {
        *out_pipeline = (__bridge void*)cached->second;
        return core::Status::success();
    }

    id<MTLFunction> function = [impl_->library newFunctionWithName:[NSString stringWithUTF8String:kernel_name.c_str()]];
    if (function == nil) {
        return core::Status::error("no kernel named \"" + kernel_name + "\" in library");
    }

    NSError*                     error = nil;
    id<MTLDevice>                device = (__bridge id<MTLDevice>)impl_->gpu->device();
    id<MTLComputePipelineState> state = [device newComputePipelineStateWithFunction:function error:&error];
    if (state == nil) {
        return core::Status::error("pipeline for \"" + kernel_name + "\" failed: " + std::string(error.localizedDescription.UTF8String));
    }

    impl_->pipelines[kernel_name] = state;
    *out_pipeline = (__bridge void*)state;
    return core::Status::success();
}

} // namespace gpu
