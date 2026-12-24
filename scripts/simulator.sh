#!/bin/bash
# Prints the id of this project's own simulator, creating it when missing.
set -euo pipefail
NAME="JellyTV Test"
id=$(xcrun simctl list devices available | grep -F "$NAME (" | grep -oE '[0-9A-F-]{36}' | head -1 || true)
if [ -z "$id" ]; then
  type=$(xcrun simctl list devicetypes | grep 'Apple TV 4K' | grep -v 1080p | head -1 | grep -oE 'com\.apple[^)]*')
  runtime=$(xcrun simctl list runtimes | grep -oE 'com\.apple\.CoreSimulator\.SimRuntime\.tvOS[^ ]*' | tail -1)
  id=$(xcrun simctl create "$NAME" "$type" "$runtime")
fi
echo "$id"
