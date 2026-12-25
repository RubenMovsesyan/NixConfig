#!/usr/bin/env bash
# Boot the simulator, install the app, launch it. Creates the device on first run.
#
#   ./ios/run.sh                         # iPhone 13 Pro, the default
#   DEVICE="iPhone 16 Pro" ./ios/run.sh
#   ./ios/run.sh --logs                  # also stream the app's NSLog output
#   ./ios/run.sh --screenshot out.png    # wait a moment, then save a screenshot
#
# Run after ./build --target ios.
set -euo pipefail
cd "$(dirname "$0")/.."

APP_NAME="__APP_NAME__"
BUNDLE_ID="__BUNDLE_ID__"
APP=".build-ios/$APP_NAME.app"
DEVICE="${DEVICE:-iPhone 13 Pro}"

if [[ ! -d "$APP" ]]; then
    echo "no $APP -- run './build --target ios' first" >&2
    exit 1
fi

# Newest installed iOS runtime unless one is given. The app's deployment target
# (IOS_VERSION in build.cpp) has to be <= this, or it installs and will not launch.
RUNTIME="${RUNTIME:-$(xcrun simctl list runtimes -j | python3 -c "
import json, sys
runtimes = [r for r in json.load(sys.stdin)['runtimes'] if r['isAvailable'] and r['platform'] == 'iOS']
runtimes.sort(key=lambda r: [int(p) for p in r['version'].split('.')])
print(runtimes[-1]['identifier'] if runtimes else '')
")}"
if [[ -z "$RUNTIME" ]]; then
    echo "no iOS simulator runtime installed -- Xcode -> Settings -> Components" >&2
    exit 1
fi

# simctl identifies devices by UDID; the name is only a label and can be ambiguous, so
# resolve it once here (on the chosen runtime) and use the UDID from then on.
udid="$(xcrun simctl list devices -j | python3 -c "
import json, sys
name, runtime = sys.argv[1], sys.argv[2]
for d in json.load(sys.stdin)['devices'].get(runtime, []):
    if d['name'] == name and d.get('isAvailable'):
        print(d['udid'])
        break
" "$DEVICE" "$RUNTIME")"

# A device type existing is not a device existing: Xcode only pre-creates the newest
# models, so an older one like the iPhone 13 Pro has to be created once.
if [[ -z "$udid" ]]; then
    echo "creating simulator: $DEVICE ($RUNTIME)"
    type_id="com.apple.CoreSimulator.SimDeviceType.$(echo "$DEVICE" | tr ' ' '-')"
    udid="$(xcrun simctl create "$DEVICE" "$type_id" "$RUNTIME")"
fi
echo "device: $DEVICE ($udid)"

# `boot` on an already-booted device exits non-zero; that is not an error here.
# `bootstatus -b` blocks until it can actually install -- `boot` returns long before.
xcrun simctl boot "$udid" 2>/dev/null || true
xcrun simctl bootstatus "$udid" -b >/dev/null

# Bring up a window to look at: Simulator.app, or DeviceHub.app, which replaced it in
# Xcode 27. The app runs either way, so a missing window is only a warning.
XCODE_APPS="$(xcode-select -p)/../Applications"
open -a Simulator --args -CurrentDeviceUDID "$udid" 2>/dev/null \
    || open "$XCODE_APPS/DeviceHub.app" 2>/dev/null \
    || echo "no Simulator.app or DeviceHub.app found: the app runs without a window" >&2

# terminate first so a re-run actually restarts the app instead of foregrounding it.
xcrun simctl terminate "$udid" "$BUNDLE_ID" 2>/dev/null || true
xcrun simctl install "$udid" "$APP"
xcrun simctl launch "$udid" "$BUNDLE_ID"
echo "launched $BUNDLE_ID"

case "${1:-}" in
    --logs)
        echo "streaming logs (ctrl-c to stop)"
        xcrun simctl spawn "$udid" log stream --level debug --style compact \
            --predicate "processImagePath CONTAINS '$APP_NAME'"
        ;;
    --screenshot)
        out="${2:-screenshot.png}"
        sleep 2
        xcrun simctl io "$udid" screenshot "$out" >/dev/null
        echo "screenshot: $out"
        ;;
esac
