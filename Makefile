SHELL := /bin/bash
export PATH := /opt/homebrew/bin:$(PATH)

BUILD := build
# "-" signs locally with no account. The Keychain refuses unsigned apps, even in the simulator.
XCODEBUILD = xcodebuild -project JellyTV.xcodeproj -scheme JellyTV \
	-destination "id=$$sim" -derivedDataPath $(BUILD)/DerivedData CODE_SIGN_IDENTITY=- -quiet

.PHONY: setup generate build test screenshot verify device clean

setup:
	command -v xcodegen >/dev/null || brew install xcodegen
	xcrun simctl list runtimes | grep -q tvOS || xcodebuild -downloadPlatform tvOS

generate:
	xcodegen generate --quiet

build: generate
	sim=$$(scripts/simulator.sh) && $(XCODEBUILD) build

test: generate
	rm -rf $(BUILD)/Tests.xcresult
	sim=$$(scripts/simulator.sh) && $(XCODEBUILD) -resultBundlePath $(BUILD)/Tests.xcresult test
	xcrun xcresulttool get test-results summary --path $(BUILD)/Tests.xcresult \
		| python3 -c 'import json,sys; r=json.load(sys.stdin); print("Tests:", r["result"], "|", r["passedTests"], "passed,", r["failedTests"], "failed")'

# The UI tests capture these, so each one shows a screen a test confirmed.
screenshot: test
	scripts/export-screenshots.py $(BUILD)/Tests.xcresult $(BUILD)/screenshots

verify: screenshot
	@echo "verify passed (fake data, simulator only)"

# Needs a paired Apple TV and a local team ID. See docs/device.md.
device: generate
	scripts/device.sh

clean:
	rm -rf $(BUILD) JellyTV.xcodeproj
