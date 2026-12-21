#!/usr/bin/env zsh
set -euo pipefail

cd "$(dirname "$0")"

STAGE_DIR="/tmp/dmg_stage_database_upn"
APP_OUT="$STAGE_DIR/Database Civitas UPN.app"
DIST_DIR="dist"
DMG_NAME="$DIST_DIR/Database Civitas UPN.dmg"

rm -rf "$STAGE_DIR"
mkdir -p "$STAGE_DIR" "$DIST_DIR"

./build_app.sh "$APP_OUT"
ln -s /Applications "$STAGE_DIR/Applications"

echo "Creating $DMG_NAME..."
rm -f "$DMG_NAME"
hdiutil create \
    -volname "Database Civitas UPN" \
    -srcfolder "$STAGE_DIR" \
    -ov \
    -format UDZO \
    "$DMG_NAME"

rm -rf "$STAGE_DIR"
ls -lh "$DMG_NAME"
