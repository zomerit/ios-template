# iOS conventions (shared / boilerplate)

> Normative rules for the `ios/` app. RFC 0094 is the design record behind them.

## What `ios/` is

A native shell around **this project's web app**: a Swift app whose whole screen is a `WKWebView`
loading the web app's Live address, plus the few things a phone can do that a page cannot — the
system sign-in sheet, haptics, external links opening in Safari, an offline screen, a launch screen
and icon. **The web app is the product; the shell is a frame.** Nothing that changes what the
product does goes in `ios/` — a new screen, a rule, a data fetch belongs in `web/` or `api/`.

## Layout

```
ios/
  App.xcodeproj/        ← never edit (identical in every project; upgrades depend on it)
  App/                  ← Swift, a synchronized folder: adding a file adds it to the target
    App.swift, AppConfig.swift, Info.plist, App.entitlements
    Shell/              ← ShellModel, ShellView, WebView (navigation policy), OfflineView
    Bridge/             ← NativeBridge (message dispatch), BridgeScript (the injected JS)
    Capabilities/       ← one file per capability: Haptics, AuthSession, ExternalLinks
    Assets.xcassets/    ← AppIcon, LaunchIcon, LaunchBackground, AccentColor
  Config/App.xcconfig   ← the ONLY project-specific file (bundle id, team, name, address, scheme)
  Config/Local.xcconfig ← git-ignored per-developer overrides
```

- **Edit only under `App/`.** `App.xcodeproj`, `Config/` and the asset catalogue's artwork are
  owned by Sapilon and the owner; a change there is a request to the iOS App page, not an edit.
- **No dependencies.** No Swift packages, no CocoaPods, no scripts in the build. Apple frameworks
  only. A capability that needs a package needs a template change first — flag it.
- A new capability is one file in `Capabilities/`, one `case` in `NativeBridge.dispatch`, and one
  method in the bridge contract below. Nothing else.
- Swift 5 language mode, iOS 17.4+, `@MainActor` on anything touching the web view or UIKit.

## `Config/App.xcconfig`

`//` starts a comment in an xcconfig, so the address is written `WEB_URL = https:/$()/host` — the
empty `$()` keeps the slashes apart and resolves to nothing. Never "fix" it to `https://`.

## The bridge (contract, version 1)

The shell injects `window.sapilonNative` at document start, **only on the web host**:

```ts
window.sapilonNative = {
  platform: 'ios',
  version: '1',
  call(method: string, params?: object): Promise<unknown>, // rejects Error('unsupported') for unknown methods
}
```

| Method         | Params                                                                          | Result                                              |
| -------------- | ------------------------------------------------------------------------------- | --------------------------------------------------- |
| `haptic`       | `{ kind: 'light' \| 'medium' \| 'heavy' \| 'success' \| 'warning' \| 'error' }` | `null`                                              |
| `openExternal` | `{ url }` (http, https, mailto, tel, sms)                                       | `null`                                              |
| `signIn`       | `{ authorizeUrl }`                                                              | `{ callbackUrl }` or `null` (carry on in page)      |
| `info`         | `{}`                                                                            | `{ platform, version, appVersion, build, webHost }` |

On the web side use the typed helpers in `@internal/lib` (`isNativeShell`, `haptic`,
`openExternal`, `signInNatively`) — never `window.sapilonNative` directly in feature code. Every
helper is a no-op outside the shell: **a web app that ignores the shell is a correct web app.**

## Sign-in

`signIn` opens the system sheet (`ASWebAuthenticationSession`) on the authorize URL and returns the
provider's callback URL — code and state, **never a token**. The page redeems the code with the
PKCE verifier it kept, exactly as in a browser. The shell never stores, logs or forwards a session
token; anything in `ios/` that does is a defect.

## What you cannot do here

**You cannot build, run or test the iOS app on the Build Server** — it needs a Mac with Xcode. Do
not try (`xcodebuild`, `swift build`, `xcrun` are not available). Say so, and point to the
project's **iOS App** page, which has the steps for building on a Mac. You can still read and edit
Swift under `App/`; keep changes small and explain what to look at after building.
