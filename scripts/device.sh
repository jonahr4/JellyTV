#!/bin/bash
# Builds, signs, installs, and opens the app on the paired Apple TV.
set -euo pipefail
cd "$(dirname "$0")/.."

[ -f .env.local ] && source .env.local
if [ -z "${DEVELOPMENT_TEAM:-}" ]; then
	echo "Missing .env.local with DEVELOPMENT_TEAM=<team ID>. See docs/device.md."; exit 1
fi

list=$(mktemp); trap 'rm -f "$list"' EXIT
xcrun devicectl list devices --json-output "$list" >/dev/null
device=$(python3 - "$list" <<'P'
import json, sys
for d in json.load(open(sys.argv[1]))["result"]["devices"]:
    h, c = d.get("hardwareProperties", {}), d.get("connectionProperties", {})
    if h.get("productType", "").startswith("AppleTV") and h.get("reality") != "simulated" and c.get("pairingState") == "paired":
        print(h["udid"]); break
P
)
if [ -z "$device" ]; then echo "No paired Apple TV found. See docs/device.md."; exit 1; fi

xcodebuild build -project JellyTV.xcodeproj -scheme JellyTV -destination "id=$device" \
	-derivedDataPath build/DeviceData -allowProvisioningUpdates -allowProvisioningDeviceRegistration \
	DEVELOPMENT_TEAM="$DEVELOPMENT_TEAM" CODE_SIGN_STYLE=Automatic -quiet
xcrun devicectl device install app --device "$device" build/DeviceData/Build/Products/Debug-appletvos/JellyTV.app
xcrun devicectl device process launch --device "$device" --terminate-existing com.jonahrothman.jellytv
