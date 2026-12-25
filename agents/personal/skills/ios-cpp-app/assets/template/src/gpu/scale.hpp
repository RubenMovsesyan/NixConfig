#pragma once

#include "core/status.hpp"
#include "gpu/gpu.hpp"
#include "gpu/shader_library.hpp"

#include <common.h>

// The placeholder scale_f32 kernel, dispatched end to end: copy in, run, wait, copy
// out. Exists as the worked example of a Metal block -- a real kernel's wrapper
// follows the same shape -- and so tests and the app can prove the GPU path executes,
// not just that a pipeline state builds.
namespace gpu {

// Multiplies `count` floats at `data` by `factor`, in place, on the GPU. Blocking.
core::Status scale(Gpu& gpu, ShaderLibrary& library, f32* data, u32 count, f32 factor);

} // namespace gpu
