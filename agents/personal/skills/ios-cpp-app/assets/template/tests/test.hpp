#pragma once

#include <cmath>
#include <functional>
#include <string>
#include <vector>

// Minimal self-registering test harness -- no framework dependency, nothing to vendor.
//
//   TEST(tensor_roundtrip) {
//       CHECK(a == b);
//       CHECK_NEAR(x, 1.0f, 1e-6f);
//   }
//
// A failing CHECK records the failure and returns from the test body, so later checks
// in the same test that depend on it do not crash. test_main.cpp runs everything and
// exits non-zero if anything failed. Pass a substring to run only matching tests.
namespace tests {

struct Case {
        const char*           name;
        std::function<void()> body;
};

std::vector<Case>& registry();

// Path to the macOS kernels.metallib this binary was built with, found relative to the
// executable so the tests run from any working directory.
const std::string& metallibPath();

void fail(const char* file, int line, const std::string& message);

struct Registrar {
        Registrar(const char* name, std::function<void()> body) { registry().push_back({name, std::move(body)}); }
};

} // namespace tests

#define TEST(name)                                                                                                                                   \
    static void                test_##name();                                                                                                    \
    static tests::Registrar    registrar_##name(#name, test_##name);                                                                             \
    static void                test_##name()

#define CHECK(expr)                                                                                                                                  \
    do {                                                                                                                                             \
        if (!(expr)) {                                                                                                                               \
            tests::fail(__FILE__, __LINE__, "CHECK(" #expr ")");                                                                                     \
            return;                                                                                                                                  \
        }                                                                                                                                            \
    } while (0)

#define CHECK_NEAR(actual, expected, tolerance)                                                                                                      \
    do {                                                                                                                                             \
        if (std::fabs((actual) - (expected)) > (tolerance)) {                                                                                        \
            tests::fail(                                                                                                                             \
                __FILE__, __LINE__,                                                                                                                  \
                "CHECK_NEAR(" #actual ", " #expected "): " + std::to_string(actual) + " vs " + std::to_string(expected)                              \
            );                                                                                                                                       \
            return;                                                                                                                                  \
        }                                                                                                                                            \
    } while (0)

// For core::Status: fails with the status's own message, which is the useful part.
#define CHECK_OK(status_expr)                                                                                                                        \
    do {                                                                                                                                             \
        auto status_ = (status_expr);                                                                                                                \
        if (!status_.ok()) {                                                                                                                         \
            tests::fail(__FILE__, __LINE__, #status_expr ": " + status_.message());                                                                  \
            return;                                                                                                                                  \
        }                                                                                                                                            \
    } while (0)
