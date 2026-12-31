#!/usr/bin/env bash
# Build, sign, notarise and package a Margin release into dist/. Publishes nothing.
#
#   scripts/release.sh                   full release: Developer ID, notarised, stapled
#   scripts/release.sh --dry-run         preflight and signing check only, builds nothing
#   scripts/release.sh --allow-unsigned  without a Developer ID: ad hoc signed, named -unsigned
#
# The version comes from the VERSION file and needs a matching "## [x.y.z]" section in CHANGELOG.md.
#
# Environment:
#   MARGIN_SIGN_IDENTITY   Developer ID Application identity (default: first one in the keychain)
#   MARGIN_NOTARY_PROFILE  notarytool keychain profile. Without it the build is signed but
#                          not notarised, and named -unnotarised. One time setup:
#                          xcrun notarytool store-credentials margin-notary --apple-id <id> --team-id <team>
#   MARGIN_SPARKLE_KEY     private key file that signs updates (default: ~/.margin-signing/sparkle.key).
#                          A full release needs it. Lose it, and installed copies cannot update any more
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST="$ROOT/dist"
APP="$DIST/Margin.app"
ENTITLEMENTS="$ROOT/Resources/Margin.entitlements"

dry_run=0
allow_unsigned=0
for arg in "$@"; do
  case "$arg" in
    --dry-run) dry_run=1 ;;
    --allow-unsigned) allow_unsigned=1 ;;
    -h|--help) sed -n '2,18p' "$0"; exit 0 ;;
    *) echo "Unknown option: $arg" >&2; exit 2 ;;
  esac
done

cd "$ROOT"
step() { printf '\n==> %s\n' "$*"; }
fail() { printf 'error: %s\n' "$*" >&2; exit 1; }

# Preflight -------------------------------------------------------------------
step "Preflight"
problems=0
problem() { printf '  FAIL  %s\n' "$*"; problems=$((problems + 1)); }
ok() { printf '  ok    %s\n' "$*"; }
warn() { printf '  warn  %s\n' "$*"; }

VERSION="$(tr -d '[:space:]' < VERSION)"
if [[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then ok "VERSION is $VERSION"
else problem "VERSION must look like 1.2.3 (found: $VERSION)"; fi

if grep -qF "## [$VERSION]" CHANGELOG.md; then ok "CHANGELOG.md has a [$VERSION] section"
else problem "CHANGELOG.md has no \"## [$VERSION]\" section"; fi

if git diff --quiet HEAD -- 2>/dev/null && git diff --cached --quiet -- 2>/dev/null; then ok "No uncommitted changes to tracked files"
else problem "Tracked files have uncommitted changes (git status)"; fi

if git rev-parse -q --verify "refs/tags/v$VERSION" >/dev/null; then ok "Tag v$VERSION exists"
else warn "Tag v$VERSION does not exist yet. Create it on the release commit before publishing"; fi

for tool in swift codesign hdiutil ditto shasum python3; do
  command -v "$tool" >/dev/null || problem "Missing tool: $tool"
done

# Signing identity ------------------------------------------------------------
step "Signing"
identity="${MARGIN_SIGN_IDENTITY:-}"
if [[ -z "$identity" ]]; then
  identity="$(security find-identity -v -p codesigning 2>/dev/null \
    | grep -m1 -o '"Developer ID Application: [^"]*"' | tr -d '"' || true)"
fi
profile="${MARGIN_NOTARY_PROFILE:-}"

if [[ -z "$identity" ]]; then
  mode=unsigned
  cat <<'BANNER'

  ************************************************************************
  *  No "Developer ID Application" identity found in the keychain.       *
  *                                                                      *
  *  A build made now is ad hoc signed and not notarised. Gatekeeper     *
  *  blocks it on other Macs until each person approves it in System     *
  *  Settings, Privacy and Security, Open Anyway.                        *
  *                                                                      *
  *  To make one anyway:  scripts/release.sh --allow-unsigned            *
  ************************************************************************

BANNER
elif [[ "$identity" != "Developer ID Application:"* ]]; then
  fail "MARGIN_SIGN_IDENTITY must be a Developer ID Application identity (found: $identity)"
elif [[ -z "$profile" ]]; then
  mode=unnotarised
  ok "Identity: $identity"
  warn "MARGIN_NOTARY_PROFILE is not set. The build will be signed but not notarised"
else
  mode=full
  ok "Identity: $identity"
  ok "Notary profile: $profile"
fi

sparkle_key="${MARGIN_SPARKLE_KEY:-$HOME/.margin-signing/sparkle.key}"
if [[ $mode == full ]]; then
  if [[ -f "$sparkle_key" ]]; then ok "Update key found"; else problem "No update key at $sparkle_key"; fi
fi

case "$mode" in
  unsigned) DMG="$DIST/Margin-$VERSION-unsigned.dmg" ;;
  unnotarised) DMG="$DIST/Margin-$VERSION-unnotarised.dmg" ;;
  full) DMG="$DIST/Margin-$VERSION.dmg" ;;
esac

if [[ $dry_run -eq 1 ]]; then
  step "Dry run"
  echo "  Mode:   $mode"
  echo "  Output: ${DMG#"$ROOT"/}"
  if [[ $mode == unsigned && $allow_unsigned -eq 0 ]]; then
    echo "  A real run stops here unless --allow-unsigned is given."
  fi
  if [[ $problems -gt 0 ]]; then
    echo "  $problems preflight problem(s). A real run stops at preflight."
    exit 1
  fi
  echo "  Nothing was built."
  exit 0
fi

[[ $problems -eq 0 ]] || fail "$problems preflight problem(s), see above"
if [[ $mode == unsigned && $allow_unsigned -eq 0 ]]; then
  fail "No Developer ID identity. Pass --allow-unsigned to build an unsigned release"
fi

# Build -----------------------------------------------------------------------
if [[ $mode == unsigned ]]; then
  MARGIN_SIGN_IDENTITY="-" "$ROOT/scripts/build-app.sh" --universal
else
  updates=0; [[ $mode == full ]] && updates=1
  MARGIN_SIGN_IDENTITY="$identity" MARGIN_REQUIRE_DEVELOPER_ID=1 MARGIN_UPDATES=$updates "$ROOT/scripts/build-app.sh" --universal
fi

# Notarise a file and print the notary log if Apple does not accept it.
notarise() {
  local file="$1" result status id
  result="$(mktemp -t margin-notary)"
  xcrun notarytool submit "$file" --keychain-profile "$profile" --wait --output-format json > "$result" || true
  status="$(plutil -extract status raw -o - "$result" 2>/dev/null || echo unknown)"
  id="$(plutil -extract id raw -o - "$result" 2>/dev/null || echo)"
  rm -f "$result"
  if [[ "$status" != "Accepted" ]]; then
    echo "Notarisation of $(basename "$file") ended with status: $status" >&2
    [[ -n "$id" ]] && xcrun notarytool log "$id" --keychain-profile "$profile" >&2
    exit 1
  fi
  echo "Notarised $(basename "$file") ($id)"
}

if [[ $mode != unsigned ]]; then
  step "Signing the app"
  codesign --force --options runtime --timestamp --entitlements "$ENTITLEMENTS" --sign "$identity" "$APP"
  codesign --verify --strict --deep -vv "$APP"

  step "Checking entitlements"
  signed="$(codesign -d --entitlements - --xml "$APP" 2>/dev/null)"
  while read -r key; do
    [[ "$signed" == *"<key>$key</key>"* ]] || fail "Entitlement missing from the signature: $key"
    echo "  $key"
  done < <(sed -n 's:.*<key>\(.*\)</key>.*:\1:p' "$ENTITLEMENTS")
fi

if [[ $mode == full ]]; then
  step "Notarising the app"
  zip="$DIST/Margin-$VERSION-notarise.zip"
  rm -f "$zip"
  ditto -c -k --keepParent "$APP" "$zip"
  notarise "$zip"
  rm -f "$zip"
  xcrun stapler staple "$APP"
  xcrun stapler validate "$APP"
  spctl -a -t exec -vv "$APP"
fi

step "Building $(basename "$DMG")"
tools="$(mktemp -d -t margin-dmg)"
trap 'rm -rf "$tools"' EXIT
python3 -m venv "$tools"
"$tools/bin/pip" -q --disable-pip-version-check install -r "$ROOT/packaging/dmg/requirements.txt"
rm -f "$DMG"
"$tools/bin/dmgbuild" -s "$ROOT/packaging/dmg/settings.py" -D here="$ROOT/packaging/dmg" -D app="$APP" "Margin" "$DMG"

if [[ $mode != unsigned ]]; then
  codesign --force --timestamp --sign "$identity" "$DMG"
  codesign --verify --strict -vv "$DMG"
fi

if [[ $mode == full ]]; then
  step "Notarising the disk image"
  notarise "$DMG"
  xcrun stapler staple "$DMG"
  xcrun stapler validate "$DMG"
  spctl -a -t open --context context:primary-signature -vv "$DMG"
fi

sha="$(shasum -a 256 "$DMG" | awk '{print $1}')"
echo "$sha  $(basename "$DMG")" > "$DMG.sha256"

if [[ $mode == full ]]; then
  step "Signing the update"
  python3 "$ROOT/scripts/appcast.py" "$DMG" "$APP" "$sparkle_key" "$DIST/appcast.xml"
fi

step "Done: ${DMG#"$ROOT"/} ($mode)"
echo "SHA-256: $sha"
echo
echo "For packaging/homebrew/margin.rb:"
echo "  version \"$VERSION\""
echo "  sha256 \"$sha\""
if [[ $mode == full ]]; then
  echo
  echo "Upload to the GitHub release v$VERSION: Margin.dmg (a copy), $(basename "$DMG"), its .sha256 and appcast.xml."
  echo "Installed copies see the update once that release is marked as latest."
else
  echo
  echo "This build is $mode. Do not publish it as the cask download."
fi
echo
echo "Nothing was uploaded or published."
