#pragma once

#include "core/status.hpp"
#include "gpu/gpu.hpp"

#include <string>

// Loads a compiled .metallib off disk and hands out compute pipeline states by kernel
// name. Every Metal block goes through this rather than calling
// newComputePipelineStateWithFunction: itself -- pipeline creation is expensive and is
// what the whole "prepare once, run many" split exists for.
namespace gpu {

class ShaderLibrary {
    public:
        explicit ShaderLibrary(Gpu& gpu);
        ~ShaderLibrary();

        ShaderLibrary(const ShaderLibrary&) = delete;
        ShaderLibrary& operator=(const ShaderLibrary&) = delete;

        // Loads a .metallib built by the `metal`/`metallib` step in build.cpp. Keep the
        // build's output path and this path in sync -- there is no default library to
        // fall back on, since a plain clang++ link produces no embedded one.
        core::Status loadFromFile(const std::string& path);

        // Builds (and caches) the pipeline state for `kernel_name`. Returns an opaque
        // id<MTLComputePipelineState> through `out_pipeline`; bridge-cast it on the
        // Obj-C++ side. Fails if the library has no such kernel.
        core::Status pipeline(const std::string& kernel_name, void** out_pipeline);

        bool loaded() const;

    private:
        class Impl;
        Impl* impl_;
};

} // namespace gpu
