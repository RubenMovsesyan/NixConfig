#import <CoreML/CoreML.h>
#import <Foundation/Foundation.h>

#include "coreml/coreml_model.hpp"

#include <cstring>

namespace coreml {


namespace {


MLComputeUnits toMLComputeUnits(ComputeUnits units) {
    switch (units) {
        case ComputeUnits::All:
            return MLComputeUnitsAll;
        case ComputeUnits::CpuAndGpu:
            return MLComputeUnitsCPUAndGPU;
        case ComputeUnits::CpuAndNeural:
            return MLComputeUnitsCPUAndNeuralEngine;
        case ComputeUnits::Cpu:
            return MLComputeUnitsCPUOnly;
    }

    return MLComputeUnitsAll;
}


std::string describe(NSError* error) {
    return error == nil ? std::string("unknown error") : std::string(error.localizedDescription.UTF8String);
}
} // namespace


struct Model::Impl {
    MLModel* model = nil;
};

Model::Model() : impl_(new Impl) {
}


Model::~Model() {
    delete impl_;
}


bool Model::loaded() const {
    return impl_->model != nil;
}


bool available() {
    // The APIs used here (MLModelConfiguration.computeUnits, compileModelAtURL:) are
    // macOS 10.14+ / iOS 12+, below every deployment target this project builds for.
    return NSClassFromString(@"MLModel") != nil;
}


core::Status Model::compile(const std::string& model_path, std::string* out_compiled_path) {
    NSURL* url = [NSURL fileURLWithPath:[NSString stringWithUTF8String:model_path.c_str()]];
    NSError* error = nil;

    NSURL* compiled = [MLModel compileModelAtURL:url error:&error];
    if (compiled == nil) {
        return core::Status::error("failed to compile \"" + model_path + "\": " + describe(error));
    }

    if (out_compiled_path != nullptr) {
        *out_compiled_path = std::string(compiled.path.UTF8String);
    }

    return core::Status::success();
}


core::Status Model::load(const std::string& path, ComputeUnits units) {
    NSString* ns_path = [NSString stringWithUTF8String:path.c_str()];
    if (![[NSFileManager defaultManager] fileExistsAtPath:ns_path]) {
        return core::Status::error("no model at \"" + path + "\"");
    }

    // An .mlpackage/.mlmodel has to be compiled before MLModel will load it; a
    // .mlmodelc is already compiled and loads directly.
    std::string load_path = path;
    if (![ns_path hasSuffix:@".mlmodelc"]) {
        core::Status compiled = compile(path, &load_path);
        if (!compiled.ok()) {
            return compiled;
        }
    }

    MLModelConfiguration* config = [[MLModelConfiguration alloc] init];
    config.computeUnits = toMLComputeUnits(units);

    NSError* error = nil;
    NSURL* url = [NSURL fileURLWithPath:[NSString stringWithUTF8String:load_path.c_str()]];
    impl_->model = [MLModel modelWithContentsOfURL:url configuration:config error:&error];
    if (impl_->model == nil) {
        return core::Status::error("failed to load \"" + load_path + "\": " + describe(error));
    }

    return core::Status::success();
}


std::vector<std::string> Model::inputNames() const {
    std::vector<std::string> names;
    if (!loaded()) {
        return names;
    }

    for (NSString* name in impl_->model.modelDescription.inputDescriptionsByName) {
        names.emplace_back(name.UTF8String);
    }

    return names;
}


std::vector<std::string> Model::outputNames() const {
    std::vector<std::string> names;
    if (!loaded()) {
        return names;
    }

    for (NSString* name in impl_->model.modelDescription.outputDescriptionsByName) {
        names.emplace_back(name.UTF8String);
    }

    return names;
}


core::Status Model::predict(const std::string& input_name, const core::Tensor& input,
                            const std::string& output_name, core::Tensor& output) {
    if (!loaded()) {
        return core::Status::error("model not loaded");
    }

    NSError* error = nil;
    NSArray<NSNumber*>* shape = @[
        @(input.batch()),
        @(input.channels()),
        @(input.height()),
        @(input.width()),
    ];

    // CoreML wants NCHW for a vision model; repacking here rather than at the call site
    // keeps the Tensor's layout field honest.
    core::Tensor nchw = input.to(core::Layout::NCHW);

    MLMultiArray* array = [[MLMultiArray alloc] initWithShape:shape
                                                     dataType:MLMultiArrayDataTypeFloat32
                                                        error:&error];
    if (array == nil) {
        return core::Status::error("failed to allocate input array: " + describe(error));
    }

    std::memcpy(array.dataPointer, nchw.data(), nchw.byteCount());

    MLDictionaryFeatureProvider* features = [[MLDictionaryFeatureProvider alloc]
        initWithDictionary:@{[NSString stringWithUTF8String:input_name.c_str()] : array}
                     error:&error];
    if (features == nil) {
        return core::Status::error("failed to bind input \"" + input_name + "\": " + describe(error));
    }

    id<MLFeatureProvider> result = [impl_->model predictionFromFeatures:features error:&error];
    if (result == nil) {
        return core::Status::error("prediction failed: " + describe(error));
    }

    MLFeatureValue* value = [result featureValueForName:[NSString stringWithUTF8String:output_name.c_str()]];
    if (value == nil || value.multiArrayValue == nil) {
        return core::Status::error("no multi-array output named \"" + output_name + "\"");
    }

    MLMultiArray* out_array = value.multiArrayValue;
    if (out_array.shape.count != 4) {
        return core::Status::error("expected a 4-D output, got " + std::to_string(out_array.shape.count) + "-D");
    }

    output = core::Tensor(static_cast<u32>(out_array.shape[0].unsignedIntValue),
                          static_cast<u32>(out_array.shape[1].unsignedIntValue),
                          static_cast<u32>(out_array.shape[2].unsignedIntValue),
                          static_cast<u32>(out_array.shape[3].unsignedIntValue), core::Layout::NCHW);
    std::memcpy(output.data(), out_array.dataPointer, output.byteCount());
    return core::Status::success();
}
} // namespace coreml
