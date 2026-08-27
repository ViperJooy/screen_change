#!/usr/bin/env bash
set -euo pipefail

# Example:
# BUNDLE_ID=com.yourcompany.ScreenChange VERSION=1.0.0 BUILD=1 \
# SIGNING_IDENTITY='3rd Party Mac Developer Application: Your Company (TEAMID)' \
# INSTALLER_SIGNING_IDENTITY='3rd Party Mac Developer Installer: Your Company (TEAMID)' \
# PROVISIONING_PROFILE=/path/to/Mac_App_Store.provisionprofile \
# scripts/build-app-store.sh

PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$PROJECT_ROOT"

: "${BUNDLE_ID:?Set BUNDLE_ID to the App ID registered in Apple Developer.}"
: "${VERSION:?Set VERSION, for example 1.0.0.}"
: "${BUILD:?Set BUILD to a new positive integer for every upload.}"
: "${SIGNING_IDENTITY:?Set SIGNING_IDENTITY to your Mac App Store distribution certificate.}"
: "${INSTALLER_SIGNING_IDENTITY:?Set INSTALLER_SIGNING_IDENTITY to your Mac App Store installer certificate.}"
: "${PROVISIONING_PROFILE:?Set PROVISIONING_PROFILE to the Mac App Store provisioning profile for BUNDLE_ID.}"
[[ -f "$PROVISIONING_PROFILE" ]] || { echo "Provisioning profile not found: $PROVISIONING_PROFILE" >&2; exit 1; }

# Optional: HTTPS URL of your publicly hosted privacy policy page.
# When set, the in-app "Privacy Policy" menu item is enabled and this same
# URL should be entered in App Store Connect → App Privacy → Privacy Policy.
PRIVACY_POLICY_URL="${PRIVACY_POLICY_URL:-}"

APP_NAME="ScreenChange"
OUTPUT_DIR="${OUTPUT_DIR:-$PROJECT_ROOT/dist/app-store}"
APP_DIR="$OUTPUT_DIR/$APP_NAME.app"
PKG_PATH="$OUTPUT_DIR/$APP_NAME-$VERSION.pkg"

swift build -c release --arch arm64 --arch x86_64
BIN_DIR="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)"

rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"
cp "$BIN_DIR/$APP_NAME" "$APP_DIR/Contents/MacOS/$APP_NAME"
cp AppStore/Info.plist "$APP_DIR/Contents/Info.plist"
cp AppStore/PrivacyInfo.xcprivacy "$APP_DIR/Contents/Resources/PrivacyInfo.xcprivacy"
cp AppStore/ScreenChange.icns "$APP_DIR/Contents/Resources/ScreenChange.icns"
cp "$PROVISIONING_PROFILE" "$APP_DIR/Contents/embedded.provisionprofile"
# Strip any quarantine / provenance xattrs the browser added during download —
# App Store validation rejects packages that contain quarantined files.
xattr -dr com.apple.quarantine "$APP_DIR" || true
xattr -dr com.apple.provenance "$APP_DIR" || true

# Ship bundled resources (e.g. status icon) directly in Contents/Resources so
# App Store validation does not see a nested SwiftPM resource bundle.
if [[ -d "Sources/ScreenChangeApp/Resources" ]]; then
  cp -R "Sources/ScreenChangeApp/Resources/." "$APP_DIR/Contents/Resources/"
fi

plutil -replace CFBundleIdentifier -string "$BUNDLE_ID" "$APP_DIR/Contents/Info.plist"
plutil -replace CFBundleShortVersionString -string "$VERSION" "$APP_DIR/Contents/Info.plist"
plutil -replace CFBundleVersion -string "$BUILD" "$APP_DIR/Contents/Info.plist"
# Required for App Store submission. `public.app-category.utilities` matches
# the category selected in App Store Connect.
plutil -replace LSApplicationCategoryType -string "public.app-category.utilities" "$APP_DIR/Contents/Info.plist"

if [[ -n "$PRIVACY_POLICY_URL" ]]; then
  plutil -replace ScreenChangePrivacyPolicyURL -string "$PRIVACY_POLICY_URL" "$APP_DIR/Contents/Info.plist"
fi

codesign --force --sign "$SIGNING_IDENTITY" --options runtime --timestamp \
  --entitlements AppStore/ScreenChange.entitlements "$APP_DIR"
codesign --verify --deep --strict --verbose=2 "$APP_DIR"
# Strip xattrs that App Store validation rejects on the package payload
# (ITMS-91109 mentions com.apple.quarantine; provenance is set by codesign so we
# leave it alone).
xattr -cr "$APP_DIR"
rm -f "$PKG_PATH"
productbuild --sign "$INSTALLER_SIGNING_IDENTITY" --component "$APP_DIR" /Applications "$PKG_PATH"
# Also clear xattrs on the finished installer before upload (some validators
# walk the archive itself).
xattr -cr "$PKG_PATH"
pkgutil --check-signature "$PKG_PATH"

echo "Built and signed: $APP_DIR"
echo "Upload this package with Transporter: $PKG_PATH"
