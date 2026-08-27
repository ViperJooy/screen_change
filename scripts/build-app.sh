#!/usr/bin/env bash
set -euo pipefail

# Optional: PRIVACY_POLICY_URL enables the in-app "Privacy Policy" menu
# item during local dev builds. Example:
#   PRIVACY_POLICY_URL=https://example.com/screenchange/privacy.html scripts/build-app.sh
PRIVACY_POLICY_URL="${PRIVACY_POLICY_URL:-}"

swift build -c release

BIN_DIR="$(swift build -c release --show-bin-path)"
APP_DIR="$BIN_DIR/ScreenChange.app"
CONTENTS_DIR="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

rm -rf "$APP_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"
cp "$BIN_DIR/ScreenChange" "$MACOS_DIR/ScreenChange"
cp "AppStore/ScreenChange.icns" "$RESOURCES_DIR/ScreenChange.icns"
# Ship bundled resources (e.g. status icon) directly in Contents/Resources.
if [[ -d "Sources/ScreenChangeApp/Resources" ]]; then
  cp -R "Sources/ScreenChangeApp/Resources/." "$RESOURCES_DIR/"
fi
cat > "$CONTENTS_DIR/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>ScreenChange</string>
    <key>CFBundleIdentifier</key>
    <string>local.screenchange.app</string>
    <key>CFBundleIconFile</key>
    <string>ScreenChange.icns</string>
    <key>CFBundleName</key>
    <string>ScreenChange</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>0.1.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>15.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.utilities</string>
</dict>
</plist>
PLIST

if [[ -n "$PRIVACY_POLICY_URL" ]]; then
  plutil -insert ScreenChangePrivacyPolicyURL -string "$PRIVACY_POLICY_URL" "$CONTENTS_DIR/Info.plist"
fi

echo "$APP_DIR"
