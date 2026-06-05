#!/bin/bash
# Builds KeepMeAwake.app — a menu-bar app that keeps the Mac awake.
set -euo pipefail

cd "$(dirname "$0")"

APP_NAME="KeepMeAwake"
APP_DIR="${APP_NAME}.app"
MACOS_DIR="${APP_DIR}/Contents/MacOS"

echo "Cleaning previous build..."
rm -rf "$APP_DIR"
mkdir -p "$MACOS_DIR"

echo "Compiling Swift sources..."
swiftc -O \
    -framework AppKit \
    -framework IOKit \
    -o "${MACOS_DIR}/${APP_NAME}" \
    Sources/main.swift

echo "Adding Info.plist..."
cp Info.plist "${APP_DIR}/Contents/Info.plist"

if [ -f AppIcon.icns ]; then
    echo "Adding app icon..."
    mkdir -p "${APP_DIR}/Contents/Resources"
    cp AppIcon.icns "${APP_DIR}/Contents/Resources/AppIcon.icns"
fi

echo "Ad-hoc code signing..."
codesign --force --sign - "$APP_DIR" 2>/dev/null || echo "  (skipped — codesign unavailable)"

echo ""
echo "✅ Built ${APP_DIR}"
echo "   Run it with:  open ${APP_DIR}"
echo "   Or install:   cp -r ${APP_DIR} /Applications/"
