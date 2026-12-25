#!/usr/bin/env bash
# Prove a scaffolded project works end to end: macOS tests, simulator build + launch
# (checked via the app's own NSLog lines and a screenshot), device build.
#
#   verify.sh <project-dir> [screenshot.png]
#
# Prints PASS/FAIL per stage and exits non-zero on the first failure. The screenshot
# path is printed so the agent can look at it.
set -uo pipefail

SELF="$(cd "$(dirname "$0")" && pwd)/$(basename "$0")"
PROJECT="$(cd "${1:?usage: verify.sh <project-dir> [screenshot.png]}" && pwd)"
SHOT="${2:-${TMPDIR:-/tmp}/ios-cpp-app-verify.png}"
cd "$PROJECT"

# Every stage runs in the project's own environment (flake.nix), as it does for the user.
if [[ -z "${IOS_VERIFY_ENV:-}" ]]; then
    [[ "$SHOT" = /* ]] || SHOT="$PROJECT/$SHOT"
    IOS_VERIFY_ENV=1 exec direnv exec "$PROJECT" "$SELF" "$PROJECT" "$SHOT"
fi

APP_NAME="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' ios/Info.plist)"
BUNDLE_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' ios/Info.plist)"
TEST_BINARY="$(echo "$APP_NAME" | tr '[:upper:]' '[:lower:]')_tests"

stage() {
    local name="$1"; shift
    local log; log="$(mktemp)"
    if "$@" >"$log" 2>&1; then
        echo "PASS  $name"
    else
        echo "FAIL  $name"; tail -30 "$log"; exit 1
    fi
}

stage "macOS build"          ./build
stage "unit tests"           ".build/bin/$TEST_BINARY"
stage "iOS simulator build"  ./build --target ios
stage "iOS device build"     ./build --target ios-device
stage "platform is iOS sim"  bash -c "otool -l .build-ios/$APP_NAME.app/$APP_NAME | grep -A3 LC_BUILD_VERSION | grep -q 'platform 7'"
stage "simulator launch"     ./ios/run.sh --screenshot "$SHOT"

# The starter app NSLogs one line per block check; all three must report ok.
udid="$(xcrun simctl list devices booted -j | python3 -c "
import json, sys
for devices in json.load(sys.stdin)['devices'].values():
    for d in devices:
        print(d['udid']); raise SystemExit
")"
checks="$(xcrun simctl spawn "$udid" log show --last 2m --style compact \
    --predicate "processImagePath CONTAINS '$APP_NAME' AND eventMessage CONTAINS '$APP_NAME check'" 2>/dev/null)"
ok="$(grep -c "check ok" <<<"$checks" || true)"
bad="$(grep -c "check FAILED" <<<"$checks" || true)"
if [[ "$ok" -ge 3 && "$bad" -eq 0 ]]; then
    echo "PASS  in-app checks (core, metal, coreml)"
else
    echo "FAIL  in-app checks: $ok ok, $bad failed"; grep "check" <<<"$checks"; exit 1
fi

size="$(sips -g pixelWidth -g pixelHeight "$SHOT" | awk '/pixel/ { printf "%s ", $2 }')"
echo "      screenshot: $SHOT (${size% }) -- read it to confirm the UI"
echo "all stages passed for $APP_NAME ($BUNDLE_ID)"
