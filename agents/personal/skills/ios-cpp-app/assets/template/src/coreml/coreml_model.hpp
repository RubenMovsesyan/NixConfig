#pragma once

#include "core/status.hpp"
#include "core/tensor.hpp"

#include <string>
#include <vector>

// Thin plain-C++ wrapper over MLModel: load a model, describe its inputs/outputs, run
// one f32 tensor through it. Everything Obj-C (MLModel, MLMultiArray, MLFeatureValue)
// stays behind Impl in coreml_model.mm.
//
// A feature that needs a model holds one of these and wraps it with whatever pre/post
// processing it needs of its own (a Metal kernel, a crop, a colour conversion).
namespace coreml {

// Which hardware CoreML may use. Mirrors MLComputeUnits so it passes straight through,
// without dragging the CoreML header into plain-C++ callers.
enum class ComputeUnits {
    All,        // CPU + GPU + Neural Engine, whatever the OS picks
    CpuAndGpu,  // no Neural Engine
    CpuAndNeural,
    Cpu,
};

class Model {
    public:
        Model();
        ~Model();

        Model(const Model&) = delete;
        Model& operator=(const Model&) = delete;

        // Accepts either a compiled .mlmodelc directory or an .mlpackage/.mlmodel,
        // which is compiled on the fly (slow -- see compile() to do it once ahead of
        // time and load the result).
        core::Status load(const std::string& path, ComputeUnits units = ComputeUnits::All);

        // Compiles an .mlpackage/.mlmodel to a .mlmodelc and reports where it landed.
        // MLModel::compileModelAtURL puts it in a temp dir, so copy it somewhere
        // durable before relying on the path.
        static core::Status compile(const std::string& model_path, std::string* out_compiled_path);

        bool loaded() const;

        // Feature names the loaded model declares, in the order CoreML reports them.
        std::vector<std::string> inputNames() const;
        std::vector<std::string> outputNames() const;

        // One forward pass: `input` is copied into an MLMultiArray bound to
        // `input_name`, and the output feature `output_name` is copied back into
        // `output` (resized to the shape CoreML returns).
        core::Status predict(const std::string& input_name, const core::Tensor& input, const std::string& output_name, core::Tensor& output);

    private:
        class Impl;
        Impl* impl_;
};

// True when this binary is running on an OS new enough for the CoreML APIs used here.
// The Neural Engine's availability is deliberately not exposed: CoreML decides per
// layer, and there is no supported API that answers it honestly.
bool available();

} // namespace coreml
