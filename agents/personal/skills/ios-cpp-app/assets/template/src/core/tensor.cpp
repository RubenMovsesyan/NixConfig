#include "core/tensor.hpp"

namespace core {


Tensor::Tensor(u32 n, u32 c, u32 h, u32 w, Layout layout)
    : n_(n), c_(c), h_(h), w_(w), layout_(layout), data_(static_cast<usize>(n) * c * h * w) {
}


Tensor Tensor::zeros(u32 n, u32 c, u32 h, u32 w, Layout layout) {
    return Tensor(n, c, h, w, layout);
}


usize Tensor::offsetOf(u32 n, u32 c, u32 h, u32 w) const {
    switch (layout_) {
        case Layout::NCHW:
            return ((static_cast<usize>(n) * c_ + c) * h_ + h) * w_ + w;
        case Layout::NHWC:
            return ((static_cast<usize>(n) * h_ + h) * w_ + w) * c_ + c;
    }

    return 0;
}


f32& Tensor::at(u32 n, u32 c, u32 h, u32 w) {
    return data_[offsetOf(n, c, h, w)];
}


const f32& Tensor::at(u32 n, u32 c, u32 h, u32 w) const {
    return data_[offsetOf(n, c, h, w)];
}


Tensor Tensor::to(Layout target) const {
    Tensor out(n_, c_, h_, w_, target);
    if (target == layout_) {
        out.data_ = data_;
        return out;
    }

    for (u32 n = 0; n < n_; ++n) {
        for (u32 c = 0; c < c_; ++c) {
            for (u32 h = 0; h < h_; ++h) {
                for (u32 w = 0; w < w_; ++w) {
                    out.at(n, c, h, w) = at(n, c, h, w);
                }
            }
        }
    }

    return out;
}


std::string Tensor::shapeString() const {
    return std::to_string(n_) + "x" + std::to_string(c_) + "x" + std::to_string(h_) + "x" + std::to_string(w_) +
           (layout_ == Layout::NCHW ? " NCHW" : " NHWC");
}
} // namespace core
