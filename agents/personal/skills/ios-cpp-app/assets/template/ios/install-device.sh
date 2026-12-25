#!/usr/bin/env bash
# Sign the device build and install it on a connected iPhone.
#
#   ./build --target ios-device
#   ./ios/install-device.sh
#
# Unlike the simulator, a device build must be code signed, and the signature has to
# reference a provisioning profile that lists this specific phone. Those assets can only
# be issued by Apple, and in practice only Xcode's automatic signing can request them --
# see the bootstrap instructions this script prints when they are missing.
#
# Run from anywhere; paths are relative to the project root.
set -euo pipefail
cd "$(dirname "$0")/.."

BUNDLE_ID="__BUNDLE_ID__"
APP=".build-ios-device/__APP_NAME__.app"
# Xcode 16+ writes profiles to the Xcode UserData path; older versions used the
# MobileDevice one. Both are searched because which one is populated depends purely on
# the Xcode version that issued the profile.
PROFILE_DIRS=(
    "$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles"
    "$HOME/Library/MobileDevice/Provisioning Profiles"
)

if [[ ! -d "$APP" ]]; then
    echo "no $APP -- run './build --target ios-device' first" >&2
    exit 1
fi

bootstrap_help() {
    cat >&2 <<'HELP'

One-time setup is needed before a device install can work:

  1. Xcode -> Settings -> Accounts -> sign in with your Apple ID.
     A free account works; it creates a "Personal Team".
  2. On the iPhone: Settings -> Privacy & Security -> Developer Mode -> on,
     then reboot. Required since iOS 16.
  3. In Xcode, make a throwaway project whose bundle identifier is exactly
     __BUNDLE_ID__, pick your team under Signing & Capabilities,
     select the iPhone as the run destination, and build once.
     That is what registers the device and issues the certificate and profile.
     The project can be deleted afterwards; the assets stay on disk.

Then re-run this script.

Note: on a free account the installed app stops launching after 7 days.
Re-run this script to refresh it.
HELP
}

# --- device -------------------------------------------------------------------------
device_json="$(mktemp)"
trap 'rm -f "$device_json"' EXIT
xcrun devicectl list devices --json-output "$device_json" >/dev/null

read -r DEVICE_ID DEVICE_UDID DEVICE_NAME <<<"$(python3 - "$device_json" <<'PY'
import json, sys
data = json.load(open(sys.argv[1]))
for d in data.get("result", {}).get("devices", []):
    props = d.get("hardwareProperties", {})
    if props.get("deviceType") == "iPhone":
        print(d["identifier"], props.get("udid", ""), d.get("deviceProperties", {}).get("name", "iPhone"))
        break
PY
)"

if [[ -z "${DEVICE_ID:-}" ]]; then
    echo "no iPhone connected (xcrun devicectl list devices shows none)" >&2
    exit 1
fi
echo "device:   $DEVICE_NAME ($DEVICE_UDID)"

# --- signing identity ---------------------------------------------------------------
# The SHA-1 is used rather than the display name: names collide and contain spaces.
IDENTITY="$(security find-identity -v -p codesigning \
    | awk '/Apple Development|iPhone Developer/ { print $2; exit }')"

if [[ -z "$IDENTITY" ]]; then
    echo "no Apple Development signing identity in the keychain" >&2
    bootstrap_help
    exit 1
fi
echo "identity: $IDENTITY"

# --- provisioning profile -----------------------------------------------------------
# Pick a profile that covers this bundle id AND lists this device. A profile that fails
# either test produces an app that installs and then refuses to launch, so both are
# checked here rather than discovered on the phone.
PROFILE="$(python3 - "$BUNDLE_ID" "$DEVICE_UDID" "${PROFILE_DIRS[@]}" <<'PY'
import datetime, glob, os, plistlib, subprocess, sys
bundle_id, udid, profile_dirs = sys.argv[1], sys.argv[2], sys.argv[3:]
paths = [p for d in profile_dirs for p in glob.glob(os.path.join(d, "*.mobileprovision"))]
best = None
for path in paths:
    try:
        raw = subprocess.run(["security", "cms", "-D", "-i", path],
                             capture_output=True, check=True).stdout
        p = plistlib.loads(raw)
    except Exception:
        continue
    app_id = p.get("Entitlements", {}).get("application-identifier", "")
    # "TEAMID.bundle.id"; a wildcard profile ends in ".*"
    suffix = app_id.split(".", 1)[1] if "." in app_id else ""
    matches = suffix == bundle_id or (suffix.endswith("*") and bundle_id.startswith(suffix[:-1]))
    if not matches:
        continue
    if udid and udid not in p.get("ProvisionedDevices", []):
        continue
    # An expired profile signs fine and then fails to install, so skip it here.
    expiry = p.get("ExpirationDate")
    if expiry and expiry.replace(tzinfo=None) < datetime.datetime.utcnow():
        continue
    # Prefer an exact bundle id over a wildcard, then the one expiring latest.
    rank = 0 if suffix == bundle_id else 1
    key = (rank, -(expiry.timestamp() if expiry else 0))
    if best is None or key < best[0]:
        best = (key, path)
print(best[1] if best else "")
PY
)"

if [[ -z "$PROFILE" ]]; then
    echo "no provisioning profile covers $BUNDLE_ID on this device" >&2
    bootstrap_help
    exit 1
fi
echo "profile:  $(basename "$PROFILE")"

# --- entitlements --------------------------------------------------------------------
# Taken from the profile itself rather than hand-written: they must agree exactly with
# what Apple issued (application-identifier, team-identifier, get-task-allow), and the
# profile is the authoritative copy.
ENTITLEMENTS="$(mktemp -t entitlements).plist"
trap 'rm -f "$device_json" "$ENTITLEMENTS"' EXIT
security cms -D -i "$PROFILE" \
    | python3 -c "
import plistlib, sys
p = plistlib.loads(sys.stdin.buffer.read())
sys.stdout.buffer.write(plistlib.dumps(p['Entitlements']))
" > "$ENTITLEMENTS"

# The profile has to travel inside the bundle under this exact name.
cp "$PROFILE" "$APP/embedded.mobileprovision"

# --- sign ------------------------------------------------------------------------------
# Nested code first: kernels.metallib is data, not code, so there is nothing nested to sign
# today -- but --force on the bundle would silently invalidate any nested signature if
# that changes, hence signing the outside last and deeply.
codesign --force --sign "$IDENTITY" --entitlements "$ENTITLEMENTS" --timestamp=none "$APP"
codesign --verify --verbose "$APP"

# --- install ---------------------------------------------------------------------------
xcrun devicectl device install app --device "$DEVICE_ID" "$APP"

cat <<EOF

installed. If it will not open, on the phone:
  Settings -> General -> VPN & Device Management -> trust your developer certificate
EOF
