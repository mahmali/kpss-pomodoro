#!/usr/bin/env bash
# Package the built .app into a distributable DMG.
# Usage: scripts/build_dmg.sh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

APP_BUNDLE="build/KPSS Pomodoro.app"
DMG_NAME="KPSS-Pomodoro-1.0.0.dmg"
VOL_NAME="KPSS Pomodoro"
STAGING_DIR="build/dmg-staging"

if [ ! -d "$APP_BUNDLE" ]; then
    echo "App bundle not found. Run scripts/build_app.sh first."
    exit 1
fi

echo "==> Preparing DMG staging directory"
rm -rf "$STAGING_DIR"
mkdir -p "$STAGING_DIR"
cp -R "$APP_BUNDLE" "$STAGING_DIR/"

# Symlink /Applications so user can drag-and-drop
ln -sf /Applications "$STAGING_DIR/Applications"

# Install instructions (Gatekeeper workaround for ad-hoc signed builds)
cp scripts/README-DMG.txt "$STAGING_DIR/Aç Beni.txt"

echo "==> Building DMG"
rm -f "build/${DMG_NAME}"
hdiutil create \
    -volname "${VOL_NAME}" \
    -srcfolder "${STAGING_DIR}" \
    -ov \
    -format UDZO \
    -fs HFS+ \
    "build/${DMG_NAME}"

echo "==> DMG created: build/${DMG_NAME}"
ls -lh "build/${DMG_NAME}"
