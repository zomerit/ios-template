# ios-template

A native iOS shell around a Sapilon project's web app (RFC 0094): a full-screen `WKWebView`
loading the project's Live address, plus what a phone can do and a page cannot — the system
sign-in sheet, haptics, external links in Safari, an offline screen, a launch screen and icon.
Swift only; no packages, no Node.

| Path                 | Purpose                                                                 |
| -------------------- | ----------------------------------------------------------------------- |
| `App.xcodeproj/`     | The Xcode project — identical in every project, never edited            |
| `App/`               | A synchronized folder: every Swift file in here is in the target        |
| `Config/App.xcconfig`| The **only** project-specific file; written by `bootstrap.sh`           |
| `bootstrap.sh`       | Install into `<project>/ios` from `IOS_*` env vars                      |
| `upgrade.sh`         | 3-way merge of template changes (same script as the other templates)    |
| `scripts/smoke.sh`   | Bootstrap a copy and build it for the simulator (macOS only)            |
| `.claude/ios.md`     | Conventions for the agent (synced from the sapilon repo at release)     |

## Bootstrap

```bash
IOS_BUNDLE_ID=com.acme.otopic IOS_DISPLAY_NAME="Otopic" IOS_WEB_HOST=web.otopic.com \
IOS_URL_SCHEME=otopic IOS_TEAM_ID=8B8PQ86Z58 IOS_ICON=./icon-1024.png IOS_LAUNCH_COLOR='#ffffff' \
  ./bootstrap.sh ~/projects/otopic-4925375d/ios
```

Then open `ios/App.xcodeproj` in Xcode, pick your team if `IOS_TEAM_ID` was not given (or put
`DEVELOPMENT_TEAM = …` in the git-ignored `Config/Local.xcconfig`), and run.

## The bridge

The shell injects `window.sapilonNative` on the web host: `call(method, params)` returns a
promise. Methods in v1: `haptic { kind }`, `openExternal { url }`, `signIn { authorizeUrl }`,
`info {}`. Unknown methods reject with `unsupported`. The web side is
`@internal/lib/native-shell.ts` in `web-template`.

## Sign-in

`signIn` opens `ASWebAuthenticationSession` with the callback `https://<WEB_HOST>/login-callback`
— a universal link, so the web app must serve `/.well-known/apple-app-site-association` naming
this bundle (Sapilon writes it when it creates the app). The callback URL (code + state, never a
token) is handed back to the page, which completes PKCE as in a browser.

## Release

Part of the lockstep platform release (`scripts/release-templates.sh` in the sapilon repo).
`scripts/smoke.sh` runs where Xcode exists and is skipped elsewhere.
