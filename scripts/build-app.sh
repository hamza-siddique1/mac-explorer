#!/bin/sh
# Builds "build/Windows Explorer.app". Set SIGN_IDENTITY to sign with your own certificate.
set -e
cd "$(dirname "$0")/.."
. scripts/env.sh
swift build -c release
APP="build/Windows Explorer.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp "$(swift build -c release --show-bin-path)/THExplorer" "$APP/Contents/MacOS/"
cp Resources/Info.plist "$APP/Contents/"
mkdir -p "$APP/Contents/Resources"
cp Resources/AppIcon.icns "$APP/Contents/Resources/"
codesign --force --sign "${SIGN_IDENTITY:--}" "$APP"
echo "Built $APP"
