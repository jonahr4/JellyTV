#!/bin/bash
# release.sh archive: builds the App Store version into build/NightFin.xcarchive.
# release.sh upload:  sends that build to App Store Connect. It does not submit it for review.
set -euo pipefail
cd "$(dirname "$0")/.."

[ -f .env.local ] && source .env.local
if [ -z "${DEVELOPMENT_TEAM:-}" ]; then
	echo "Missing .env.local with DEVELOPMENT_TEAM=<team ID>. See docs/device.md."; exit 1
fi
archive=build/NightFin.xcarchive

case "${1:-}" in
archive)
	# Apple refuses a build number it has seen, so this one grows with every commit.
	number=$(git rev-list --count HEAD)
	rm -rf "$archive"
	xcodebuild archive -project JellyTV.xcodeproj -scheme JellyTV -destination "generic/platform=tvOS" -archivePath "$archive" \
		-derivedDataPath build/ReleaseData CURRENT_PROJECT_VERSION="$number" DEVELOPMENT_TEAM="$DEVELOPMENT_TEAM" CODE_SIGN_STYLE=Automatic -quiet
	app="$archive/Products/Applications/JellyTV.app"
	for file in PrivacyInfo.xcprivacy PrivacyPolicy.txt Acknowledgements.txt demo.mp4; do
		[ -f "$app/$file" ] || { echo "The app is missing $file"; exit 1; }
	done
	echo "NightFin $(plutil -extract CFBundleShortVersionString raw "$app/Info.plist") ($(plutil -extract CFBundleVersion raw "$app/Info.plist")) is ready in $archive"
	;;
upload)
	[ -d "$archive" ] || { echo "Run make archive first."; exit 1; }
	options=$(mktemp); trap 'rm -f "$options"' EXIT
	plutil -create xml1 "$options"
	plutil -insert method -string app-store-connect "$options"
	plutil -insert destination -string upload "$options"
	plutil -insert signingStyle -string automatic "$options"
	plutil -insert teamID -string "$DEVELOPMENT_TEAM" "$options"
	xcodebuild -exportArchive -archivePath "$archive" -exportOptionsPlist "$options" -exportPath build/Upload -allowProvisioningUpdates
	;;
*) echo "Usage: release.sh archive|upload"; exit 1 ;;
esac
