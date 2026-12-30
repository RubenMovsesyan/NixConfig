#include "core/status.hpp"
#include "core/tensor.hpp"
#include "test.hpp"

TEST(status_success_and_error) {
    core::Status ok = core::Status::success();
    CHECK(ok.ok());
    CHECK(static_cast<bool>(ok));

    core::Status bad = core::Status::error("nope");
    CHECK(!bad.ok());
    CHECK(bad.message() == "nope");
}


TEST(tensor_shape) {
    core::Tensor tensor(1, 3, 4, 5);
    CHECK(tensor.elementCount() == 60);
    CHECK(tensor.byteCount() == 60 * sizeof(f32));
    CHECK(tensor.shapeString() == "1x3x4x5 NCHW");
}


TEST(tensor_layout_roundtrip) {
    core::Tensor nchw(1, 3, 4, 4, core::Layout::NCHW);
    for (usize i = 0; i < nchw.elementCount(); ++i) {
        nchw.data()[i] = static_cast<f32>(i);
    }

    core::Tensor nhwc = nchw.to(core::Layout::NHWC);
    CHECK(nhwc.layout() == core::Layout::NHWC);

    // Same logical element, different place in memory.
    CHECK(nhwc.at(0, 2, 1, 3) == nchw.at(0, 2, 1, 3));
    CHECK(nhwc.data()[1] == nchw.at(0, 1, 0, 0));

    core::Tensor back = nhwc.to(core::Layout::NCHW);
    for (usize i = 0; i < back.elementCount(); ++i) {
        CHECK(back.data()[i] == nchw.data()[i]);
    }
}
