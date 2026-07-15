#!/usr/bin/env bash
# Build KPSSPomodoro.app from swift-built executable + Info.plist + icon.
# Usage: scripts/build_app.sh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

APP_NAME="KPSSPomodoro"
DISPLAY_NAME="KPSS Pomodoro"
APP_BUNDLE="build/${DISPLAY_NAME}.app"

echo "==> Cleaning build/ and stopping any running instance"
pkill -9 -f "${APP_NAME}" 2>/dev/null || true
rm -rf build
mkdir -p build

echo "==> Building icon"
swift scripts/make_icon.swift

echo "==> Building release binary (universal arm64+x86_64)"
swift build -c release --arch arm64 --arch x86_64

BIN_PATH=".build/apple/Products/Release/${APP_NAME}"
if [ ! -f "$BIN_PATH" ]; then
    # Fallback path for single-arch builds
    BIN_PATH="$(swift build -c release --show-bin-path)/${APP_NAME}"
fi

echo "==> Assembling .app bundle"
mkdir -p "${APP_BUNDLE}/Contents/MacOS"
mkdir -p "${APP_BUNDLE}/Contents/Resources"

cp "$BIN_PATH" "${APP_BUNDLE}/Contents/MacOS/${APP_NAME}"
cp App/Info.plist "${APP_BUNDLE}/Contents/Info.plist"
cp build/AppIcon.icns "${APP_BUNDLE}/Contents/Resources/AppIcon.icns"

# Copy Swift Package resource bundle. For universal builds it lives under
# .build/apple/Products/Release; for single-arch it's next to the binary.
BUNDLE_NAME="${APP_NAME}_${APP_NAME}.bundle"
BUNDLE_CANDIDATES=(
    ".build/apple/Products/Release/${BUNDLE_NAME}"
    "$(swift build -c release --show-bin-path 2>/dev/null)/${BUNDLE_NAME}"
)
for candidate in "${BUNDLE_CANDIDATES[@]}"; do
    if [ -d "$candidate" ]; then
        cp -R "$candidate" "${APP_BUNDLE}/Contents/Resources/"
        echo "==> Copied resource bundle: $candidate"
        break
    fi
done

# PkgInfo file (helps macOS recognize the app)
printf 'APPL????' > "${APP_BUNDLE}/Contents/PkgInfo"

echo "==> Ad-hoc code signing (local run only)"
codesign --force --deep --sign - --entitlements App/KPSSPomodoro.entitlements "${APP_BUNDLE}" || true

echo "==> Done: ${APP_BUNDLE}"
