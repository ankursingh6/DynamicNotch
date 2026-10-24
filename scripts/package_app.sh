#!/bin/bash
set -e

APP_NAME="DynamicNotch"
BUILD_DIR=".build/release"
APP_BUNDLE="${APP_NAME}.app"
CONTENTS_DIR="${APP_BUNDLE}/Contents"
MACOS_DIR="${CONTENTS_DIR}/MacOS"
RESOURCES_DIR="${CONTENTS_DIR}/Resources"

echo "Building release binary..."
swift build -c release

echo "Creating ${APP_BUNDLE}..."
rm -rf "${APP_BUNDLE}"
mkdir -p "${MACOS_DIR}"
mkdir -p "${RESOURCES_DIR}"

cp "${BUILD_DIR}/${APP_NAME}" "${MACOS_DIR}/${APP_NAME}"
cp "Sources/DynamicNotch/Info.plist" "${CONTENTS_DIR}/Info.plist"

# Ad-hoc code sign for macOS local execution
codesign --force --deep --sign - "${APP_BUNDLE}"

echo "Successfully built and signed ${APP_BUNDLE}!"
