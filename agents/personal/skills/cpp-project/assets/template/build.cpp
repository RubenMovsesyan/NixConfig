#include "buildcpp/build.hpp"

int main(int argc, char** argv) {
    initLog(4096);
    Build build(".build", "clang++", argc, argv);
    BuildGroup& group = build.addGroup();
    group.addCompileFlag("-std=c++23");
    group.addCompileFlag("-Wall");
    group.addCompileFlag("-Wextra");
    group.addInclude(Include<Direct>("src"));
    group.addInclude(Include<Direct>("external/devtools"));

    Task& main = group.addTask(Object("src/main.cpp"));
    group.addTask(Binary("__PROJECT_NAME__"), {main});
    build.build();
    return 0;
}
