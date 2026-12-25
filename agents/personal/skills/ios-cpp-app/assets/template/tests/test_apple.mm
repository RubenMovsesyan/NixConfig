#include "test.hpp"

#include "coreml/coreml_model.hpp"
#include "gpu/gpu.hpp"
#include "gpu/scale.hpp"
#include "gpu/shader_library.hpp"

#include <vector>

TEST(gpu_device) {
    gpu::Gpu gpu;
    CHECK(gpu.valid());
    CHECK(gpu.maxThreadsPerThreadgroup() > 0);
}

TEST(gpu_scale_kernel) {
    gpu::Gpu           gpu;
    gpu::ShaderLibrary library(gpu);
    CHECK_OK(library.loadFromFile(tests::metallibPath()));

    // Not a multiple of any threadgroup width, so the ragged tail is exercised.
    std::vector<f32> data(1000);
    for (usize i = 0; i < data.size(); ++i) {
        data[i] = static_cast<f32>(i);
    }

    CHECK_OK(gpu::scale(gpu, library, data.data(), static_cast<u32>(data.size()), 2.5f));
    for (usize i = 0; i < data.size(); ++i) {
        CHECK_NEAR(data[i], static_cast<f32>(i) * 2.5f, 1e-4f);
    }
}

TEST(gpu_missing_kernel_is_an_error) {
    gpu::Gpu           gpu;
    gpu::ShaderLibrary library(gpu);
    CHECK_OK(library.loadFromFile(tests::metallibPath()));

    void* pipeline = nullptr;
    CHECK(!library.pipeline("does_not_exist", &pipeline).ok());
}

TEST(coreml_reachable) {
    CHECK(coreml::available());

    // A real error from MLModel proves the framework is linked and reachable without
    // needing a model in the tree.
    coreml::Model model;
    core::Status  status = model.load("does/not/exist.mlpackage");
    CHECK(!status.ok());
    CHECK(!model.loaded());
}
