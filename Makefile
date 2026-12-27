SHELL := /bin/bash
export PATH := /opt/homebrew/bin:$(PATH)

BUILD := build
# "-" signs locally with no account. The Keychain refuses unsigned apps, even in the simulator.
XCODEBUILD = xcodebuild -project JellyTV.xcodeproj -scheme JellyTV \
	-destination "id=$$sim" -derivedDataPath $(BUILD)/DerivedData CODE_SIGN_IDENTITY=- -quiet

.PHONY: setup generate build test screenshot verify device store archive upload clean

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

# App Store pictures, videos, and website, all from the demo library. Needs Python with Pillow.
# The first Python that has Pillow.
PICTURES = $(shell for p in $$(which -a python3); do $$p -c "import PIL" 2>/dev/null && echo $$p && break; done)
STORE_SHOTS = home movie version related movies show episodes player next-episode
store: generate
	@[ -n "$(PICTURES)" ] || { echo "Pillow is missing. Install it with: python3 -m pip install pillow"; exit 1; }
	rm -rf $(BUILD)/Store.xcresult
	sim=$$(scripts/simulator.sh) && TEST_RUNNER_STORE=1 $(XCODEBUILD) -parallel-testing-enabled NO -resultBundlePath $(BUILD)/Store.xcresult \
		$(foreach t,testPictures testTabs testPlayer,-only-testing:JellyTVUITests/StoreTests/$(t)) test
	scripts/export-screenshots.py $(BUILD)/Store.xcresult $(BUILD)/store-raw $(addprefix store-,$(STORE_SHOTS)) >/dev/null
	$(PICTURES) scripts/make-store-art.py
	scripts/record-preview.sh
	xcrun swiftc -O -swift-version 5 scripts/make-preview.swift -o $(BUILD)/make-preview 2>/dev/null
	$(BUILD)/make-preview
	$(PICTURES) scripts/make-site.py
	$(PICTURES) scripts/check-store.py

# Builds the App Store version. Sends nothing.
archive: generate
	scripts/release.sh archive

# Sends the last archive to App Store Connect. Only Jonah runs this.
upload:
	scripts/release.sh upload

clean:
	rm -rf $(BUILD) JellyTV.xcodeproj
