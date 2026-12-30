#!/usr/bin/env bash
# Scaffold a C++ / Obj-C++ iOS app (buildcpp, no Xcode project) from assets/template.
#
#   new-project.sh <dest-dir> <AppName> <bundle.id> [--hf-model <org/repo>]
#
# <AppName>   letters/digits, starts with a letter; becomes the .app and executable name.
#             Its lowercase form names the test binary (<appname>_tests).
# <bundle.id> reverse-DNS, e.g. dev.someone.appname.
# --hf-model  also write tools/download_model.sh pinned to the repo's current commit,
#             and run it (adds the `hf` CLI to the project's flake.nix).
#
# Leaves the project uncommitted; run verify.sh next.
set -euo pipefail

SKILL_DIR="$(cd "$(dirname "$0")/.." && pwd)"
TEMPLATE="$SKILL_DIR/assets/template"
STYLE="$SKILL_DIR/../format-cpp/assets" # the code layout, from the skill next to this one

die() { echo "error: $*" >&2; exit 1; }

[[ $# -ge 3 ]] || die "usage: new-project.sh <dest-dir> <AppName> <bundle.id> [--hf-model <org/repo>]"
DEST="$1"; APP_NAME="$2"; BUNDLE_ID="$3"; shift 3
HF_MODEL=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --hf-model) HF_MODEL="${2:-}"; shift 2 ;;
        *) die "unknown option $1" ;;
    esac
done

[[ "$APP_NAME" =~ ^[A-Za-z][A-Za-z0-9]*$ ]] || die "AppName must be letters/digits, starting with a letter: $APP_NAME"
[[ "$BUNDLE_ID" =~ ^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$ ]] || die "bundle id must be reverse-DNS: $BUNDLE_ID"
APP_SLUG="$(echo "$APP_NAME" | tr '[:upper:]' '[:lower:]')"

# Called from inside another project's Nix shell, xcrun and clang++ would be Nix's.
unset SDKROOT DEVELOPER_DIR
PATH="/usr/bin:$PATH"

# --- toolchain -----------------------------------------------------------------------
# Full Xcode, not just the Command Line Tools: metal/metallib and simulators only ship
# with Xcode. And Apple's clang, not Homebrew LLVM, or framework headers go missing.
xcodebuild -version >/dev/null 2>&1 || die "full Xcode required (sudo xcode-select -s /Applications/Xcode.app)"
xcrun -sdk macosx -f metal >/dev/null 2>&1 || die "metal compiler missing -- install Xcode's Metal toolchain"
xcrun --sdk iphonesimulator --show-sdk-path >/dev/null || die "no iPhoneSimulator SDK"
clang++ --version | grep -q "Apple clang" || die "clang++ is not Apple clang ($(command -v clang++))"
xcrun simctl list runtimes | grep -q "^iOS" || die "no iOS simulator runtime -- Xcode -> Settings -> Components"

command -v direnv >/dev/null || die "direnv missing (it comes with the nixconfig)"
command -v nix >/dev/null || die "nix missing"

[[ -f "$STYLE/format" && -f "$STYLE/clang-format" ]] || die "the format-cpp skill is missing: $STYLE"

# --- destination ---------------------------------------------------------------------
if [[ -e "$DEST" ]]; then
    [[ -d "$DEST" ]] || die "$DEST exists and is not a directory"
    # Allow an empty dir, or one holding only .git -- never overwrite real files.
    if [[ -n "$(ls -A "$DEST" | grep -v '^\.git$' || true)" ]]; then
        die "$DEST is not empty"
    fi
fi
mkdir -p "$DEST"
DEST="$(cd "$DEST" && pwd)"

# --- files ---------------------------------------------------------------------------
cp -R "$TEMPLATE/." "$DEST/"
mkdir -p "$DEST/tools"
cp "$STYLE/clang-format" "$DEST/.clang-format"
cp "$STYLE/format" "$DEST/tools/format"
find "$DEST" -type f ! -path '*/.git/*' -print0 | xargs -0 perl -pi -e \
    "s/__BUNDLE_ID__/$BUNDLE_ID/g; s/__APP_NAME__/$APP_NAME/g; s/__APP_SLUG__/$APP_SLUG/g"
chmod +x "$DEST/ios/run.sh" "$DEST/ios/install-device.sh" "$DEST/tools/format"
echo "files:      $DEST"

# --- git + submodules ----------------------------------------------------------------
cd "$DEST"
[[ -d .git ]] || git init -q -b main
git submodule add -q git@github.com:RubenMovsesyan/buildcpp.git buildcpp
git submodule add -q git@github.com:RubenMovsesyan/devtools.git external/devtools
echo "submodules: buildcpp, external/devtools"

# --- environment ---------------------------------------------------------------------
# flake.nix is tracked first: in a git repo, a flake only sees tracked files.
if [[ -n "$HF_MODEL" ]]; then
    perl -pi -e 's/# (python3Packages\.huggingface-hub) #/$1 #/' flake.nix
fi
git add flake.nix .envrc
direnv allow .
direnv exec . true   # builds the devShell and writes flake.lock
git add flake.lock
echo "env:        flake.nix, loaded by direnv"

# --- optional model ------------------------------------------------------------------
if [[ -n "$HF_MODEL" ]]; then
    REVISION="$(curl -fsSL "https://huggingface.co/api/models/$HF_MODEL" \
        | python3 -c "import json, sys; print(json.load(sys.stdin)['sha'])")" \
        || die "could not resolve $HF_MODEL on the Hugging Face Hub"
    NAME="${HF_MODEL##*/}"
    cat > tools/download_model.sh <<EOF
#!/usr/bin/env bash
# Download $HF_MODEL into models/. Pinned to a commit so every checkout gets the same
# weights; bump REVISION deliberately when upgrading.
#
#   ./tools/download_model.sh
#
# Needs the Hugging Face CLI, from flake.nix (python3Packages.huggingface-hub). models/ is gitignored except .gitkeep.
set -euo pipefail
cd "\$(dirname "\$0")/.."

REPO="$HF_MODEL"
REVISION="$REVISION"
DEST="models/$NAME"

if ! command -v hf >/dev/null; then
    echo "hf not found -- run inside the project environment (direnv allow, or nix develop)" >&2
    exit 1
fi

hf download "\$REPO" --revision "\$REVISION" --local-dir "\$DEST"
echo "downloaded \$REPO@\${REVISION:0:8} -> \$DEST"
EOF
    chmod +x tools/download_model.sh
    perl -pi -e 's|^(clang\+\+ -std=c\+\+23 build.cpp -o build .*)$|$1\n./tools/download_model.sh                 # model -> models/|' README.md
    echo "model:      $HF_MODEL@${REVISION:0:8} -> tools/download_model.sh"
    direnv exec . ./tools/download_model.sh
fi

# --- bootstrap the build script ------------------------------------------------------
direnv exec . clang++ -std=c++23 build.cpp -o build
echo "bootstrap:  ./build ready"
echo
echo "next: $SKILL_DIR/scripts/verify.sh $DEST"
