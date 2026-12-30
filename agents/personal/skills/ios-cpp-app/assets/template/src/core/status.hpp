#pragma once

#include <string>
#include <utility>

// Cheap, copyable failure carrier. The Apple-facing blocks (gpu/, coreml/) sit on an
// Obj-C boundary where errors arrive as NSError; throwing those back across it is a
// trap, so every boundary function returns a Status instead.
namespace core {


class Status {
public:
    Status() = default;

    static Status success() {
        return Status();
    }

    static Status error(std::string message) {
        return Status(std::move(message));
    }

    bool ok() const {
        return message_.empty();
    }

    explicit operator bool() const {
        return ok();
    }

    const std::string& message() const {
        return message_;
    }

private:
    explicit Status(std::string message) : message_(std::move(message)) {
    }

    std::string message_;
};
} // namespace core
