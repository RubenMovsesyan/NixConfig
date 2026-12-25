#pragma once

#include <common.h>

#include <string>

// Shared Metal device + command queue, so every block in the app submits to the same
// queue instead of each making its own. Plain C++: the Metal objects live behind Impl,
// defined only in gpu.mm.
namespace gpu {

class Gpu {
    public:
        Gpu();
        ~Gpu();

        Gpu(const Gpu&) = delete;
        Gpu& operator=(const Gpu&) = delete;

        // False when MTLCreateSystemDefaultDevice() returned nil -- no Metal device
        // (headless CI, some VMs). Every accessor below returns nullptr then.
        bool valid() const;

        // Device name ("Apple M3 Pro") and whether it shares memory with the CPU, which
        // decides whether a buffer needs an explicit blit back from GPU memory.
        std::string name() const;
        bool        hasUnifiedMemory() const;

        // Largest threadgroup the device will dispatch -- the ceiling on a kernel's
        // threadsPerThreadgroup.
        u32 maxThreadsPerThreadgroup() const;

        // Opaque id<MTLDevice>/id<MTLCommandQueue>. Bridge-cast back with
        // (__bridge id<...>) on the Obj-C++ side -- kept as void* here so this header
        // stays plain C++.
        void* device() const;
        void* commandQueue() const;

    private:
        class Impl;
        Impl* impl_;
};

} // namespace gpu
