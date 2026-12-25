#include <metal_stdlib>

using namespace metal;

// Placeholder kernel. It exists so the .metal -> .air -> .metallib step in build.cpp is
// exercised end to end (and the tests have something to dispatch) before any real
// kernel is written. Scales a flat f32 buffer in place.
kernel void scale_f32(
    device float*       data  [[buffer(0)]],
    constant float&     factor [[buffer(1)]],
    constant uint&      count  [[buffer(2)]],
    uint                index  [[thread_position_in_grid]]
) {
    if (index >= count) {
        return;
    }
    data[index] *= factor;
}
