#!/bin/bash
set -euo pipefail

APP_NAME="DynamicNotch"
VERSION="${1:-1.0.0}"
APP_BUNDLE="${APP_NAME}.app"
DMG_NAME="${APP_NAME}-${VERSION}.dmg"
STAGING_DIR="$(mktemp -d /tmp/DynamicNotch-DMG.XXXXXX)"

cleanup() {
    rm -rf "${STAGING_DIR}"
}
trap cleanup EXIT

echo "=== 1. Generating AppIcon.icns if needed ==="
if [ ! -f "AppIcon.icns" ]; then
    swift scripts/generate_icon.swift
fi

echo "=== 2. Building Universal Release binary (arm64 + x86_64) ==="
swift build -c release --arch arm64 --arch x86_64

BIN_DIR="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)"
BIN_PATH="${BIN_DIR}/${APP_NAME}"
if [ ! -f "${BIN_PATH}" ]; then
    if [ -f ".build/out/Products/Release/${APP_NAME}" ]; then
        BIN_PATH=".build/out/Products/Release/${APP_NAME}"
    elif [ -f ".build/apple/Products/Release/${APP_NAME}" ]; then
        BIN_PATH=".build/apple/Products/Release/${APP_NAME}"
    else
        echo "Error: Could not find release binary at ${BIN_PATH}" >&2
        exit 1
    fi
fi

echo "Using binary: ${BIN_PATH}"
lipo -info "${BIN_PATH}"

echo "=== 3. Assembling ${APP_BUNDLE} bundle ==="
BUNDLE_DIR="${STAGING_DIR}/${APP_BUNDLE}"
mkdir -p "${BUNDLE_DIR}/Contents/MacOS"
mkdir -p "${BUNDLE_DIR}/Contents/Resources"

cp "${BIN_PATH}" "${BUNDLE_DIR}/Contents/MacOS/${APP_NAME}"
chmod +x "${BUNDLE_DIR}/Contents/MacOS/${APP_NAME}"
cp "Sources/DynamicNotch/Info.plist" "${BUNDLE_DIR}/Contents/Info.plist"
echo -n "APPL????" > "${BUNDLE_DIR}/Contents/PkgInfo"
cp "AppIcon.icns" "${BUNDLE_DIR}/Contents/Resources/AppIcon.icns"

# Strip extended attributes and sign bundle cleanly
xattr -cr "${BUNDLE_DIR}"
if [ -n "${SIGNING_IDENTITY:-}" ]; then
    codesign --force --deep --options runtime --sign "${SIGNING_IDENTITY}" "${BUNDLE_DIR}"
else
    codesign --force --deep --sign - "${BUNDLE_DIR}"
fi

# Add /Applications symlink for drag-and-drop install
ln -s /Applications "${STAGING_DIR}/Applications"

echo "=== 4. Creating compressed DMG: ${DMG_NAME} ==="
rm -f "${DMG_NAME}"
hdiutil create \
    -volname "${APP_NAME}" \
    -srcfolder "${STAGING_DIR}" \
    -ov \
    -format UDZO \
    "${DMG_NAME}"

shasum -a 256 "${DMG_NAME}"
echo "=== Created ${DMG_NAME} successfully! ==="
