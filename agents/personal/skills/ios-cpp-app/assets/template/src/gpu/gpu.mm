#import <Metal/Metal.h>

#include "gpu/gpu.hpp"

namespace gpu {


struct Gpu::Impl {
    id<MTLDevice> device;
    id<MTLCommandQueue> queue;
};

Gpu::Gpu() : impl_(new Impl) {
    impl_->device = MTLCreateSystemDefaultDevice();
    impl_->queue = [impl_->device newCommandQueue];
}


Gpu::~Gpu() {
    delete impl_;
}


bool Gpu::valid() const {
    return impl_->device != nil && impl_->queue != nil;
}


std::string Gpu::name() const {
    if (!valid()) {
        return "<no metal device>";
    }

    return std::string([impl_->device.name UTF8String]);
}


bool Gpu::hasUnifiedMemory() const {
    return valid() && impl_->device.hasUnifiedMemory;
}


u32 Gpu::maxThreadsPerThreadgroup() const {
    if (!valid()) {
        return 0;
    }

    return static_cast<u32>(impl_->device.maxThreadsPerThreadgroup.width);
}


void* Gpu::device() const {
    return (__bridge void*)impl_->device;
}


void* Gpu::commandQueue() const {
    return (__bridge void*)impl_->queue;
}
} // namespace gpu
