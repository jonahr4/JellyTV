#!/bin/bash
# Records the simulator while the preview test drives the demo. Leaves build/preview/raw.mp4 and build/preview/marks.txt.
set -euo pipefail
cd "$(dirname "$0")/.."
sim=$(scripts/simulator.sh)
rm -rf build/preview build/Preview.xcresult; mkdir -p build/preview
xcrun simctl boot "$sim" 2>/dev/null || true
xcrun simctl bootstatus "$sim" >/dev/null

xcrun simctl io "$sim" recordVideo --codec h264 --force build/preview/raw.mp4 2>build/preview/recorder.log & recorder=$!
trap 'kill -INT $recorder 2>/dev/null || true' EXIT
until grep -q "Recording started" build/preview/recorder.log; do sleep 0.02; done
python3 -c 'import time; print("start", time.time())' > build/preview/marks.txt

TEST_RUNNER_STORE=1 xcodebuild test -project JellyTV.xcodeproj -scheme JellyTV -destination "id=$sim" \
	-derivedDataPath build/DerivedData CODE_SIGN_IDENTITY=- -quiet -parallel-testing-enabled NO \
	-resultBundlePath build/Preview.xcresult -only-testing:JellyTVUITests/StoreTests/testPreview
kill -INT $recorder; wait $recorder || true

marks=$(mktemp -d); xcrun xcresulttool export attachments --path build/Preview.xcresult --output-path "$marks" >/dev/null
grep -hoE '(home|movie|show|play)(-end)? [0-9]{10}\.[0-9]+$' "$marks"/*.txt | sort -k2 >> build/preview/marks.txt
cat build/preview/marks.txt
