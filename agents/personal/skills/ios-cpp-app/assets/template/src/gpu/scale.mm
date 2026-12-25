#import <Metal/Metal.h>

#include "gpu/scale.hpp"

#include <algorithm>
#include <cstring>

namespace gpu {

core::Status scale(Gpu& gpu, ShaderLibrary& library, f32* data, u32 count, f32 factor) {
    if (count == 0) {
        return core::Status::success();
    }

    void*        raw_pipeline = nullptr;
    core::Status status = library.pipeline("scale_f32", &raw_pipeline);
    if (!status) {
        return status;
    }

    id<MTLDevice>               device = (__bridge id<MTLDevice>)gpu.device();
    id<MTLCommandQueue>         queue = (__bridge id<MTLCommandQueue>)gpu.commandQueue();
    id<MTLComputePipelineState> pipeline = (__bridge id<MTLComputePipelineState>)raw_pipeline;

    // Shared storage: on Apple silicon (and the simulator) CPU and GPU see the same
    // memory, so there is no blit back -- the memcpy out below reads the GPU's result.
    const usize   bytes = static_cast<usize>(count) * sizeof(f32);
    id<MTLBuffer> buffer = [device newBufferWithBytes:data length:bytes options:MTLResourceStorageModeShared];
    if (buffer == nil) {
        return core::Status::error("failed to allocate a " + std::to_string(bytes) + " byte buffer");
    }

    id<MTLCommandBuffer>         command_buffer = [queue commandBuffer];
    id<MTLComputeCommandEncoder> encoder = [command_buffer computeCommandEncoder];
    [encoder setComputePipelineState:pipeline];
    [encoder setBuffer:buffer offset:0 atIndex:0];
    [encoder setBytes:&factor length:sizeof(factor) atIndex:1];
    [encoder setBytes:&count length:sizeof(count) atIndex:2];

    // dispatchThreads lets Metal handle the ragged last threadgroup; the kernel's own
    // bounds check covers devices that round up anyway.
    const NSUInteger width = std::min<NSUInteger>(pipeline.maxTotalThreadsPerThreadgroup, count);
    [encoder dispatchThreads:MTLSizeMake(count, 1, 1) threadsPerThreadgroup:MTLSizeMake(width, 1, 1)];
    [encoder endEncoding];

    [command_buffer commit];
    [command_buffer waitUntilCompleted];

    if (command_buffer.error != nil) {
        return core::Status::error("scale_f32 failed: " + std::string(command_buffer.error.localizedDescription.UTF8String));
    }

    std::memcpy(data, buffer.contents, bytes);
    return core::Status::success();
}

} // namespace gpu
