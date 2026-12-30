#!/usr/bin/env bash
# Build, sign, notarize and package a Margin release.
#
#   VERSION=0.1.0 MARGIN_NOTARY_PROFILE=margin-notary scripts/release.sh
#
# One time setup for the notary profile:
#   xcrun notarytool store-credentials margin-notary --apple-id <id> --team-id <team>
#
# Prints the gh release command at the end. It does not publish anything.
set -euo pipefail

VERSION="${VERSION:-0.1.0}"
PROFILE="${MARGIN_NOTARY_PROFILE:?Set MARGIN_NOTARY_PROFILE to a notarytool keychain profile name}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST="$ROOT/dist"
APP="$DIST/Margin.app"
DMG="$DIST/Margin-$VERSION.dmg"
ZIP="$DIST/Margin-$VERSION-notarize.zip"

export VERSION
MARGIN_REQUIRE_DEVELOPER_ID=1 "$ROOT/scripts/build-app.sh" --universal

echo "==> Notarizing app"
rm -f "$ZIP"
ditto -c -k --keepParent "$APP" "$ZIP"
xcrun notarytool submit "$ZIP" --keychain-profile "$PROFILE" --wait
xcrun stapler staple "$APP"
rm -f "$ZIP"

echo "==> Building $DMG"
stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT
cp -R "$APP" "$stage/"
ln -s /Applications "$stage/Applications"
rm -f "$DMG"
hdiutil create -volname "Margin" -srcfolder "$stage" -fs HFS+ -format UDZO -ov "$DMG"

identity="$(codesign -dvv "$APP" 2>&1 | sed -n 's/^Authority=\(Developer ID Application: .*\)$/\1/p' | head -n1)"
codesign --force --timestamp --sign "$identity" "$DMG"

echo "==> Notarizing dmg"
xcrun notarytool submit "$DMG" --keychain-profile "$PROFILE" --wait
xcrun stapler staple "$DMG"
spctl --assess --type open --context context:primary-signature --verbose "$DMG" || true

sha="$(shasum -a 256 "$DMG" | awk '{print $1}')"
echo "$sha  $(basename "$DMG")" > "$DMG.sha256"

echo
echo "SHA-256: $sha"
echo
echo "To publish, run:"
echo "  gh release create v$VERSION \"$DMG\" \"$DMG.sha256\" --repo StampUI/margin --title \"Margin $VERSION\" --generate-notes"
