# The wiring / implementation boundary

Loaded on demand by the `wiring-only` skill. Two jobs: tell you where the
line is, and tell you what a stub looks like in the language at hand.

## The test

> If two competent engineers implemented this body from the user's
> description, could they reasonably write different code?

- **Yes** — it encodes a decision. That is behavior. Declare it, leave an
  empty body with a `TODO:` naming what belongs there.
- **No** — the body is forced; there is one sane thing it could be and it
  is straight-line. That is plumbing. Write it.

When you cannot tell, it is behavior. Under-writing costs the user thirty
seconds; over-writing costs them a code review against something they did
not ask for and may not notice is wrong.

## Plumbing — write it

- Constructor member-init lists; assigning constructor params to members.
- Dependency injection: storing injected collaborators.
- Registration and factory glue: `registry.add(...)`,
  `bind_interface(Foo::create)`, plugin tables, `switch` dispatch tables
  whose arms are all `TODO` stubs.
- Trivial accessors: return a member, assign a member.
- Pure forwarding: `return impl_->foo(x);` with nothing added.
- Includes, forward declarations, using-declarations, namespace scaffolding.
- Export lists, module manifests, CMake/BUILD/package entries.
- `= default` / `= delete` on special members when the intent is obvious.

## Behavior — leave a TODO

- Any branch, loop, or early return that encodes a rule.
- Validation, error mapping, retry, fallback, timeout handling.
- Arithmetic beyond trivial; parsing; formatting; serialization.
- Locking, ordering, or resource-acquisition sequences that matter.
- Anything where you would have asked "what should happen if…?"

## Worked grey-zone calls

| Case | Call |
|---|---|
| Constructor that only stores its arguments | **Write it** |
| Constructor that validates arguments and throws | Declare; TODO the validation |
| Getter returning a member | **Write it** |
| Getter that lazily initializes on first call | TODO — caching is a decision |
| Setter that assigns | **Write it** |
| Setter that clamps or normalizes the value | TODO |
| `operator==` / `__eq__` | TODO — *which* fields participate is a decision |
| Destructor with nothing to release | `= default` |
| Destructor that must tear down in an order | TODO |
| Move/copy ctor when members are all trivially copyable | `= default` |
| A `switch` that dispatches to methods you also stubbed | **Write it** — the dispatch is structure; the arms are stubs |

## Stub forms by language

Preferred shape is the user's: **empty body + `TODO:` comment + whatever
minimum return the compiler demands.** Where a language cannot express
that, use the idiomatic filler noted below.

| Language | Stub body | Notes |
|---|---|---|
| C++ | `{ /* TODO: <what> */ return {}; }` | Declare in the header, define in the `.cpp` with the stub body. `return {};` covers most types; use `return nullptr;` for raw/smart pointers, `return 0;` for arithmetic. A non-void function that falls off the end is UB, not a warning — always return something. |
| Rust | `{ todo!("<what>") }` | An empty body will not compile for a non-unit return, and there is no universal default. `todo!()` type-checks as `!` and satisfies any return type. This is the one place the "empty body" rule cannot hold. |
| Go | `{ /* TODO: <what> */ return nil }` | Zero values: `nil`, `0`, `""`, `false`. Named returns let you write a bare `return`. |
| Python | `...` or `pass` under a docstring | Keep type hints on the signature — they are wiring. Use `raise NotImplementedError("TODO: …")` only on abstract bases where a silent `pass` would be inherited by accident. |
| TypeScript | `{ /* TODO: <what> */ return undefined as never; }` | Under `strict`, an empty non-void body errors. `throw new Error("TODO: …")` is cleaner when the return type is awkward. |
| Java | `{ /* TODO: <what> */ return null; }` | `throw new UnsupportedOperationException("TODO: …")` for interfaces' default methods. |
| C# | `{ /* TODO: <what> */ return default; }` | `default` covers every type. |
| GLSL / Metal | GLSL: `void main() { /* TODO: <what> */ outColor = vec4(0.0); }`; Metal: `return float4(0.0);`, an empty body for a kernel | Write to each output once, so it compiles and the output counts as used. |

**Shaders** need different questions in step 1: ownership, async and error types don't
apply. The wiring is the interface with the CPU side: stage inputs and outputs, bindings
and sets (buffer and texture indices in Metal), push constants, the uniform struct's
layout (it must match the CPU struct, padding included), the entry point's name, and the
build entry. The math is behavior.

Make every TODO say *what* belongs there, not just `TODO`. `// TODO:
implement` is noise; `// TODO: evict by LRU once capacity_ is exceeded`
is a spec.

## Typecheck commands for step 3

Check `AGENTS.md` and the build files first — a repo-specific command
always wins, and commands run in the project's own environment (`direnv exec .` or
`nix develop -c`): compilers aren't installed globally. Otherwise:

| Language | Command |
|---|---|
| C++ (buildcpp: a root `build.cpp`) | `./build` (once per checkout first: `clang++ -std=c++23 build.cpp -o build`) |
| C++ (CMake) | `cmake --build build -j` (configure first if `build/` is absent) |
| C++ (Bazel) | `bazel build //path/to:target` |
| C++ (loose) | `clang++ -fsyntax-only -std=c++23 file.cpp` |
| GLSL | `glslc <file> -o /dev/null` |
| Metal | `xcrun -sdk macosx metal -c <file> -o /dev/null` |
| Rust | `cargo check` |
| Go | `go build ./...` |
| Python | `mypy <paths>` or `pyright` if configured; else `python -m compileall` |
| TypeScript | `npx tsc --noEmit` |
| Java | `mvn -q compile` / `./gradlew compileJava` |

Building a whole large repo to validate one new header is usually waste —
prefer the narrowest target that covers the files you touched, and say
which one you used.

## Disclosure format for step 4

```
Wrote (plumbing):
  Cache::Cache(size_t)          member-init only
  Cache::size() const           returns member

TODO left:
  src/cache.cpp:24   evict by LRU once capacity_ is exceeded
  src/cache.cpp:31   decide hit/miss accounting

Decided without asking:
  used std::unordered_map for the index (say if you want std::map)
```
