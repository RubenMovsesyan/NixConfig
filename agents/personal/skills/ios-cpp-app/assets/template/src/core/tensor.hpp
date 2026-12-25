#pragma once

#include <common.h>

#include <initializer_list>
#include <string>
#include <vector>

// Plain-C++ storage for numeric data moving in and out of the gpu/ and coreml/ blocks.
// Nothing Apple-specific lives here on purpose, so a block can be swapped (Metal
// kernel <-> CoreML model) without the caller changing shape.
namespace core {

// Layout of the four dimensions in memory. CoreML's MLMultiArray for a vision model is
// NCHW; a Metal texture read/write is naturally NHWC. Both appear, so a tensor always
// says which one it is instead of leaving it to a comment at the call site.
enum class Layout {
    NCHW,
    NHWC,
};

// Dense, owning, f32, 4-D. Shape is always stored logically as (n, c, h, w); `layout`
// only decides the strides, not the meaning of the fields. No strided views and no
// non-f32 element types yet — add them when a block actually needs one rather than
// guessing at the interface now.
class Tensor {
    public:
        Tensor() = default;
        Tensor(u32 n, u32 c, u32 h, u32 w, Layout layout = Layout::NCHW);

        static Tensor zeros(u32 n, u32 c, u32 h, u32 w, Layout layout = Layout::NCHW);

        u32    batch() const { return n_; }
        u32    channels() const { return c_; }
        u32    height() const { return h_; }
        u32    width() const { return w_; }
        Layout layout() const { return layout_; }

        usize elementCount() const { return static_cast<usize>(n_) * c_ * h_ * w_; }
        usize byteCount() const { return elementCount() * sizeof(f32); }

        f32*       data() { return data_.data(); }
        const f32* data() const { return data_.data(); }

        // Index by logical (n, c, h, w) whatever the layout — the stride maths is the
        // whole point of carrying `layout_` around.
        f32&       at(u32 n, u32 c, u32 h, u32 w);
        const f32& at(u32 n, u32 c, u32 h, u32 w) const;

        // Repacked copy. Returns a plain copy when `target` already matches.
        Tensor to(Layout target) const;

        // "1x3x256x256 NCHW" — for logging and error messages.
        std::string shapeString() const;

    private:
        usize offsetOf(u32 n, u32 c, u32 h, u32 w) const;

        u32              n_ = 0;
        u32              c_ = 0;
        u32              h_ = 0;
        u32              w_ = 0;
        Layout           layout_ = Layout::NCHW;
        std::vector<f32> data_;
};

} // namespace core
