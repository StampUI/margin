#!/usr/bin/env bash
# Build dist/Margin.app from the SwiftPM package.
#
#   scripts/build-app.sh              release build for this Mac's architecture
#   scripts/build-app.sh --universal  arm64 + x86_64
#   scripts/build-app.sh --install    also quit Margin, copy to /Applications and open it
#
# The version comes from the VERSION file. The build number is the commit count.
# Both are written into the built Info.plist; Resources/Info.plist keeps placeholders.
#
# Environment:
#   MARGIN_SIGN_IDENTITY  codesign identity to use (overrides auto detection)
#   MARGIN_REQUIRE_DEVELOPER_ID=1  fail unless a Developer ID identity is used
#   MARGIN_UPDATES=1      let the app update itself from the GitHub releases. Set by release.sh only,
#                         so a copy you build is never replaced by ours
set -euo pipefail

PRODUCT="Margin"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION="$(tr -d '[:space:]' < "$ROOT/VERSION")"
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "VERSION must look like 1.2.3 (found: $VERSION)" >&2; exit 1; }
BUILD="$(git -C "$ROOT" rev-list --count HEAD 2>/dev/null || echo 0)"
DIST="$ROOT/dist"
APP="$DIST/$PRODUCT.app"

install=0
universal=0
for arg in "$@"; do
  case "$arg" in
    --install) install=1 ;;
    --universal) universal=1 ;;
    -h|--help) sed -n '2,13p' "$0"; exit 0 ;;
    *) echo "Unknown option: $arg" >&2; exit 2 ;;
  esac
done

cd "$ROOT"

echo "==> Building $PRODUCT $VERSION ($BUILD)"
# Sparkle is a public download. Without this, SwiftPM asks for your GitHub password in the keychain.
build_args=(-c release --product "$PRODUCT" --disable-keychain)
if [[ $universal -eq 1 ]]; then
  build_args+=(--arch arm64 --arch x86_64)
fi
swift build "${build_args[@]}"
bin_dir="$(swift build "${build_args[@]}" --show-bin-path)"
binary="$bin_dir/$PRODUCT"
[[ -x "$binary" ]] || { echo "Missing binary: $binary" >&2; exit 1; }

echo "==> Assembling $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$binary" "$APP/Contents/MacOS/$PRODUCT"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" "$APP/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $BUILD" "$APP/Contents/Info.plist"
if [[ "${MARGIN_UPDATES:-0}" == 1 ]]; then
  # The public half of the key that signs updates. The app installs nothing that is not signed with it.
  /usr/libexec/PlistBuddy \
    -c "Add :SUFeedURL string ${MARGIN_FEED_URL:-https://github.com/StampUI/margin/releases/latest/download/appcast.xml}" \
    -c "Add :SUPublicEDKey string $(tr -d '[:space:]' < "$ROOT/packaging/sparkle.pub")" \
    -c "Add :SUEnableAutomaticChecks bool true" \
    -c "Add :SUVerifyUpdateBeforeExtraction bool true" \
    "$APP/Contents/Info.plist"
fi
# Made by scripts/make-icon.sh.
cp "$ROOT/Resources/AppIcon.icns" "$ROOT/Resources/Assets.car" "$APP/Contents/Resources/"
# Copy SwiftPM resource bundles, if any target declares resources.
for bundle in "$bin_dir"/*.bundle; do
  [[ -e "$bundle" ]] && cp -R "$bundle" "$APP/Contents/Resources/"
done
# Sparkle installs updates. Its XPC services are for sandboxed apps only, so they stay out.
mkdir -p "$APP/Contents/Frameworks"
sparkle="$APP/Contents/Frameworks/Sparkle.framework"
ditto "$bin_dir/Sparkle.framework" "$sparkle"
rm -rf "$sparkle/XPCServices" "$sparkle/Versions/B/XPCServices" \
  "$sparkle/Headers" "$sparkle/PrivateHeaders" "$sparkle/Modules" \
  "$sparkle/Versions/B/Headers" "$sparkle/Versions/B/PrivateHeaders" "$sparkle/Versions/B/Modules"
cp "$ROOT/packaging/Sparkle-LICENSE.txt" "$APP/Contents/Resources/"
printf 'APPL????' > "$APP/Contents/PkgInfo"
plutil -lint "$APP/Contents/Info.plist" >/dev/null

# macOS ties the Accessibility grant to the code signature, so a stable identity
# keeps the clock takeover working across rebuilds (ad hoc means re-granting each time).
identity="${MARGIN_SIGN_IDENTITY:-}"
if [[ -z "$identity" ]]; then
  identities="$(security find-identity -v -p codesigning 2>/dev/null || true)"
  identity="$(printf '%s\n' "$identities" | grep -m1 -o '"Developer ID Application: [^"]*"' | tr -d '"' || true)"
  if [[ -z "$identity" ]]; then
    identity="$(printf '%s\n' "$identities" | grep -m1 -o '"Apple Development: [^"]*"' | tr -d '"' || true)"
  fi
  identity="${identity:--}"
fi
if [[ "${MARGIN_REQUIRE_DEVELOPER_ID:-0}" == 1 && "$identity" != "Developer ID Application:"* ]]; then
  echo "A Developer ID Application identity is required (found: $identity)" >&2
  exit 1
fi

echo "==> Signing with: $identity"
sign_args=(--force --options runtime --sign "$identity")
if [[ "$identity" == "Developer ID Application:"* ]]; then
  sign_args+=(--timestamp)
else
  sign_args+=(--timestamp=none)
fi
# From the inside out: helpers, framework, app.
for part in "$sparkle/Versions/B/Autoupdate" "$sparkle/Versions/B/Updater.app" "$sparkle"; do
  codesign "${sign_args[@]}" "$part"
done
codesign "${sign_args[@]}" --entitlements "$ROOT/Resources/Margin.entitlements" "$APP"
codesign --verify --strict --deep --verbose=2 "$APP"
echo "==> Built $APP"

if [[ $install -eq 1 ]]; then
  echo "==> Installing to /Applications"
  osascript -e "tell application id \"com.stampui.margin\" to quit" >/dev/null 2>&1 || true
  for _ in 1 2 3 4 5 6 7 8 9 10; do
    pgrep -x "$PRODUCT" >/dev/null || break
    sleep 0.3
  done
  pkill -x "$PRODUCT" 2>/dev/null || true
  rm -rf "/Applications/$PRODUCT.app"
  cp -R "$APP" "/Applications/$PRODUCT.app"
  open "/Applications/$PRODUCT.app"
fi
