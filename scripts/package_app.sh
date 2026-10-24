#!/bin/bash
set -e

APP_NAME="DynamicNotch"
BUILD_DIR=".build/release"
APP_BUNDLE="${APP_NAME}.app"
CONTENTS_DIR="${APP_BUNDLE}/Contents"
MACOS_DIR="${CONTENTS_DIR}/MacOS"
RESOURCES_DIR="${CONTENTS_DIR}/Resources"

echo "=== 1. Building AppIcon if needed ==="
if [ ! -f "AppIcon.icns" ]; then
    swift scripts/generate_icon.swift
fi

echo "=== 2. Building release binary ==="
swift build -c release

echo "=== 3. Packaging ${APP_BUNDLE} ==="
rm -rf "${APP_BUNDLE}"
mkdir -p "${MACOS_DIR}"
mkdir -p "${RESOURCES_DIR}"

# Binary
cp "${BUILD_DIR}/${APP_NAME}" "${MACOS_DIR}/${APP_NAME}"
chmod +x "${MACOS_DIR}/${APP_NAME}"

# Info.plist & PkgInfo
cp "Sources/DynamicNotch/Info.plist" "${CONTENTS_DIR}/Info.plist"
echo -n "APPL????" > "${CONTENTS_DIR}/PkgInfo"

# App Icon
cp "AppIcon.icns" "${RESOURCES_DIR}/AppIcon.icns"

# Clean quarantine and hidden attributes
xattr -cr "${APP_BUNDLE}"

# Code sign for local macOS execution
codesign --force --deep --sign - "${APP_BUNDLE}"

echo "=== 4. Installing to /Applications/${APP_BUNDLE} ==="
rm -rf "/Applications/${APP_BUNDLE}"
cp -R "${APP_BUNDLE}" "/Applications/${APP_BUNDLE}"
xattr -cr "/Applications/${APP_BUNDLE}"
codesign --force --deep --sign - "/Applications/${APP_BUNDLE}"

# Refresh LaunchServices database so macOS Finder and Spotlight immediately pick up the icon
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "/Applications/${APP_BUNDLE}" "${APP_BUNDLE}" 2>/dev/null || true
touch "/Applications/${APP_BUNDLE}" "${APP_BUNDLE}"

echo "=== DynamicNotch successfully built, styled, and installed to /Applications! ==="
