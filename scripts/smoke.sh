#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# smoke.sh — smoke-test ios-template before tagging a release.
#
# Bootstraps a copy with example values into a temp dir (so the bootstrap itself is exercised),
# then builds it for the iOS Simulator without signing. Needs Xcode; on a machine without it
# the check is skipped with a notice rather than failed — only a Mac can build this.
#
# Usage: bash scripts/smoke.sh
# ---------------------------------------------------------------------------
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

if ! command -v xcodebuild >/dev/null 2>&1; then
  echo "  ⚠ ios-template smoke skipped — xcodebuild not available on this machine"
  exit 0
fi

echo "  Bootstrapping into $TMP/ios …"
IOS_BUNDLE_ID=com.example.smoke IOS_DISPLAY_NAME="Smoke" IOS_WEB_HOST=smoke.example.com \
  IOS_URL_SCHEME=smoke IOS_LAUNCH_COLOR='#123456' "$ROOT/bootstrap.sh" "$TMP/ios" >/dev/null

grep -q 'WEB_URL = https:/\$()/smoke.example.com' "$TMP/ios/Config/App.xcconfig" || { echo "  ✗ xcconfig WEB_URL not written with the \$() guard"; exit 1; }
! grep -rq 'acme\|example.app' "$TMP/ios/App" || { echo "  ✗ leftover placeholder text in App/"; exit 1; }

# RFC 0135 P2 — the sign-in screen hands the refresh cookie to the web view; it never reads one.
! grep -rnE '[Cc]ookie[A-Za-z]*\.value' "$ROOT/App" || { echo "  ✗ Swift reads a cookie's value (RFC 0135 P2)"; exit 1; }
grep -q 'API_PATH = /api' "$TMP/ios/Config/App.xcconfig" || { echo "  ✗ xcconfig API_PATH not written"; exit 1; }

echo "  Building for the iOS Simulator …"
xcodebuild -project "$TMP/ios/App.xcodeproj" -scheme App \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath "$TMP/DerivedData" \
  CODE_SIGNING_ALLOWED=NO -quiet build

# The build settings must resolve from the xcconfig, or the bootstrap wrote a file nobody reads.
plist="$(find "$TMP/DerivedData/Build/Products" -name Info.plist -path '*App.app/*' | head -1)"
[[ -n "$plist" ]] || { echo "  ✗ built Info.plist not found"; exit 1; }
[[ "$(/usr/libexec/PlistBuddy -c 'Print :WebURL' "$plist")" == "https://smoke.example.com" ]] || { echo "  ✗ WebURL did not resolve from the xcconfig"; exit 1; }
[[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$plist")" == "com.example.smoke" ]] || { echo "  ✗ bundle id did not resolve from the xcconfig"; exit 1; }
[[ "$(/usr/libexec/PlistBuddy -c 'Print :ApiPath' "$plist")" == "/api" ]] || { echo "  ✗ ApiPath did not resolve from the xcconfig"; exit 1; }
[[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleURLTypes:0:CFBundleURLSchemes:0' "$plist")" == "smoke" ]] || { echo "  ✗ URL scheme did not resolve from the xcconfig"; exit 1; }

echo "  ✓ ios-template builds from a bootstrapped copy"
