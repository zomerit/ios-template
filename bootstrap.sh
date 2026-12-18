#!/usr/bin/env bash
# bootstrap.sh — install this template into a project's ios/ folder and write Config/App.xcconfig.
#
# Usage:
#   IOS_BUNDLE_ID=com.acme.myapp IOS_DISPLAY_NAME="My App" IOS_WEB_HOST=web.myapp.example.com \
#   IOS_URL_SCHEME=myapp [IOS_TEAM_ID=ABCDE12345] [IOS_ICON=/path/icon-1024.png] \
#   [IOS_LAUNCH_COLOR='#ffffff'] [IOS_API_PATH=/api] ./bootstrap.sh <target-dir>
#
# Required: IOS_BUNDLE_ID, IOS_DISPLAY_NAME, IOS_WEB_HOST, IOS_URL_SCHEME.
# Optional: IOS_TEAM_ID (else the developer sets it in Config/Local.xcconfig), IOS_ICON (a
# 1024×1024 opaque PNG, used for the app icon and the launch mark), IOS_LAUNCH_COLOR (#rrggbb),
# IOS_API_PATH (where the api answers on the web host; /api by default — RFC 0135).
#
# The Xcode project is copied as-is and never edited — every project-specific value goes
# through the xcconfig (RFC 0094 P3).
set -euo pipefail

TARGET="${1:?Usage: $0 <target-dir>  (with IOS_BUNDLE_ID, IOS_DISPLAY_NAME, IOS_WEB_HOST, IOS_URL_SCHEME set)}"
TMPL="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VERSION="$(git -C "$TMPL" describe --tags --exact-match 2>/dev/null || git -C "$TMPL" describe --tags --abbrev=0 2>/dev/null || git -C "$TMPL" rev-parse --short HEAD)"

fail() { echo "bootstrap: $*" >&2; exit 1; }
require() { [[ -n "${!1:-}" ]] || fail "$1 is not set — $2"; }

require IOS_BUNDLE_ID "the reverse-DNS bundle identifier, e.g. com.acme.myapp"
require IOS_DISPLAY_NAME "the name under the icon, e.g. My App"
require IOS_WEB_HOST "the host the app loads, e.g. web.myapp.example.com (no scheme, no path)"
require IOS_URL_SCHEME "the app's link scheme, e.g. myapp"

[[ "$IOS_BUNDLE_ID" =~ ^[A-Za-z0-9]+(\.[A-Za-z0-9-]+)+$ ]] || fail "IOS_BUNDLE_ID '$IOS_BUNDLE_ID' is not reverse-DNS (letters, digits, dots, hyphens)"
[[ "$IOS_WEB_HOST" =~ ^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+$ ]] || fail "IOS_WEB_HOST '$IOS_WEB_HOST' must be a bare lowercase host name"
[[ "$IOS_URL_SCHEME" =~ ^[a-z][a-z0-9-]*$ ]] || fail "IOS_URL_SCHEME '$IOS_URL_SCHEME' must be lowercase letters, digits or hyphens, starting with a letter"
[[ -z "${IOS_TEAM_ID:-}" || "$IOS_TEAM_ID" =~ ^[A-Z0-9]{10}$ ]] || fail "IOS_TEAM_ID '$IOS_TEAM_ID' must be the 10-character Apple Team ID"
[[ -z "${IOS_LAUNCH_COLOR:-}" || "$IOS_LAUNCH_COLOR" =~ ^#[0-9A-Fa-f]{6}$ ]] || fail "IOS_LAUNCH_COLOR '$IOS_LAUNCH_COLOR' must be #rrggbb"
[[ -z "${IOS_API_PATH:-}" || "$IOS_API_PATH" =~ ^/[A-Za-z0-9/_-]*$ ]] || fail "IOS_API_PATH '$IOS_API_PATH' must be a path like /api"
[[ ! -e "$TARGET/Config/App.xcconfig" ]] || fail "$TARGET already has Config/App.xcconfig — refusing to overwrite an existing app"

mkdir -p "$TARGET"

# ── copy the template (template-maintenance files excluded) ─────────────────
git -C "$TMPL" ls-files | while IFS= read -r f; do
  case "$f" in
    bootstrap.sh|upgrade.sh|.templateignore|.base-version|LICENSE|CONTRIBUTING.md|SECURITY.md|CODE_OF_CONDUCT.md|README.md|scripts/*) continue ;;
  esac
  mkdir -p "$TARGET/$(dirname "$f")"
  cp "$TMPL/$f" "$TARGET/$f"
done

# ── the one project-specific file ───────────────────────────────────────────
# `//` opens a comment in an xcconfig; `https:/$()/host` keeps the slashes apart and the
# empty $() resolves to nothing at build time.
cat > "$TARGET/Config/App.xcconfig" <<XC
// App.xcconfig — the only project-specific file in ios/. Written by Sapilon; edit a value here
// (a new version, a new address), never the Xcode project.
//
// \`//\` starts a comment, so a URL is written as https:/\$()/host — the empty \$() resolves to nothing.

PRODUCT_BUNDLE_IDENTIFIER = ${IOS_BUNDLE_ID}
DEVELOPMENT_TEAM = ${IOS_TEAM_ID:-}
APP_DISPLAY_NAME = ${IOS_DISPLAY_NAME}
MARKETING_VERSION = 1.0
CURRENT_PROJECT_VERSION = 1
WEB_HOST = ${IOS_WEB_HOST}
WEB_URL = https:/\$()/${IOS_WEB_HOST}
URL_SCHEME = ${IOS_URL_SCHEME}
// Where the app's api answers on the web host — the native sign-in screen posts there (RFC 0135).
API_PATH = ${IOS_API_PATH:-/api}

// Per-developer overrides (git-ignored): your DEVELOPMENT_TEAM, or a Rehearsal WEB_URL to test against.
#include? "Local.xcconfig"
XC

# ── artwork ─────────────────────────────────────────────────────────────────
if [[ -n "${IOS_ICON:-}" ]]; then
  [[ -f "$IOS_ICON" ]] || fail "IOS_ICON '$IOS_ICON' not found"
  [[ "$(head -c 8 "$IOS_ICON" | od -An -tx1 | tr -d ' \n')" == "89504e470d0a1a0a" ]] || fail "IOS_ICON must be a PNG"
  cp "$IOS_ICON" "$TARGET/App/Assets.xcassets/AppIcon.appiconset/AppIcon.png"
  cp "$IOS_ICON" "$TARGET/App/Assets.xcassets/LaunchIcon.imageset/LaunchIcon.png"
fi

if [[ -n "${IOS_LAUNCH_COLOR:-}" ]]; then
  hex="${IOS_LAUNCH_COLOR#\#}"
  component() { printf '%.3f' "$(echo "scale=6; $((16#${hex:$1:2})) / 255" | bc)"; }
  cat > "$TARGET/App/Assets.xcassets/LaunchBackground.colorset/Contents.json" <<JSON
{
  "colors" : [
    {
      "color" : {
        "color-space" : "srgb",
        "components" : {
          "alpha" : "1.000",
          "blue" : "$(component 4)",
          "green" : "$(component 2)",
          "red" : "$(component 0)"
        }
      },
      "idiom" : "universal"
    }
  ],
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}
JSON
fi

echo "$VERSION" > "$TARGET/.base-version"
echo "Bootstrapped ios/ (base: $VERSION) — $IOS_DISPLAY_NAME · $IOS_BUNDLE_ID · https://$IOS_WEB_HOST"
