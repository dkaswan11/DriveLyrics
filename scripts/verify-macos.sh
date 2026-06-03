#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

if ! command -v swift >/dev/null 2>&1; then
  echo "swift is required but was not found on PATH." >&2
  exit 1
fi

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "xcodegen is required but was not found on PATH. Install it with: brew install xcodegen" >&2
  exit 1
fi

xcode-select -p
xcodebuild -version

xcodegen generate
swift test
xcodebuild \
  -scheme DriveLyrics \
  -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO \
  build
