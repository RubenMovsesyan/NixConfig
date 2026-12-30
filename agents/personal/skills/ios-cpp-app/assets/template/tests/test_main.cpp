#define RLOG_IMPLEMENTATION
#include <rlog.h>

#include "test.hpp"

#include <cstdio>
#include <filesystem>

namespace tests {


namespace {


int g_failures_in_case = 0;
std::string g_metallib_path;
} // namespace


std::vector<Case>& registry() {
    static std::vector<Case> cases;
    return cases;
}


const std::string& metallibPath() {
    return g_metallib_path;
}


void fail(const char* file, int line, const std::string& message) {
    ++g_failures_in_case;
    std::fprintf(stderr, "    %s:%d: %s\n", file, line, message.c_str());
}
} // namespace tests


int main(int argc, char** argv) {
    initLog(4096);

    // .build/bin/<tests> -> .build/shaders/kernels.metallib, wherever it is run from.
    namespace fs = std::filesystem;
    tests::g_metallib_path =
        (fs::absolute(argv[0]).parent_path().parent_path() / "shaders" / "kernels.metallib").string();

    const std::string filter = argc > 1 ? argv[1] : "";

    int passed = 0;
    int failed = 0;
    for (const tests::Case& test : tests::registry()) {
        if (!filter.empty() && std::string(test.name).find(filter) == std::string::npos) {
            continue;
        }

        tests::g_failures_in_case = 0;
        test.body();
        if (tests::g_failures_in_case == 0) {
            ++passed;
            std::printf("  pass  %s\n", test.name);
        } else {
            ++failed;
            std::printf("  FAIL  %s\n", test.name);
        }
    }

    std::printf("\n%d passed, %d failed\n", passed, failed);
    return failed == 0 ? 0 : 1;
}
