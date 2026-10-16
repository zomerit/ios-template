# iOS conventions (shared / boilerplate)

> Normative rules for the `ios/` app. RFC 0094 is the design record behind them.

## What `ios/` is

A native shell around **this project's web app**: a Swift app whose whole screen is a `WKWebView`
loading the web app's Live address, plus the few things a phone can do that a page cannot — its own
sign-in screen, haptics, the share sheet, the App Store rating prompt, external links opening in
Safari, an offline screen, a launch screen and icon. **The web app is the product; the shell is a
frame.** Nothing that changes what the product does goes in `ios/` — a new screen, a rule, a data
fetch belongs in `web/` or `api/`. The sign-in screen is the one native screen, and it exists only
to sign the web app in.

## Layout

```
ios/
  App.xcodeproj/        ← never edit (identical in every project; upgrades depend on it)
  App/                  ← Swift, a synchronized folder: adding a file adds it to the target
    App.swift, AppConfig.swift, Info.plist, App.entitlements, Localizable.xcstrings
    Shell/              ← ShellModel (which screen shows), ShellView, WebView (navigation policy), OfflineView
    SignIn/             ← the native sign-in screen: AuthClient, SignInModel, the step views
    Bridge/             ← NativeBridge (message dispatch), BridgeScript (the injected JS)
    Capabilities/       ← one file per capability: Haptics, Share, Review, Channel, AuthSession, ExternalLinks
    Assets.xcassets/    ← AppIcon, LaunchIcon, LaunchBackground, AccentColor
  Config/App.xcconfig   ← the ONLY project-specific file (bundle id, team, name, address, scheme, api path)
  Config/Local.xcconfig ← git-ignored per-developer overrides
```

- **Edit only under `App/`.** `App.xcodeproj`, `Config/` and the asset catalogue's artwork are
  owned by Sapilon and the owner; a change there is a request to the iOS App page, not an edit.
- **No dependencies.** No Swift packages, no CocoaPods, no scripts in the build. Apple frameworks
  only. A capability that needs a package needs a template change first — flag it.
- A new capability is one file in `Capabilities/`, one `case` in `NativeBridge.dispatch`, its name in
  `NativeBridge.methods`, and one method in the bridge contract below. Nothing else.
- Swift 5 language mode, iOS 17.4+, `@MainActor` on anything touching the web view or UIKit.
- Text the sign-in screen shows goes through `String(localized:)` / `Text("…")` so
  `Localizable.xcstrings` can carry other languages.

## `Config/App.xcconfig`

`//` starts a comment in an xcconfig, so the address is written `WEB_URL = https:/$()/host` — the
empty `$()` keeps the slashes apart and resolves to nothing. Never "fix" it to `https://`.

## The bridge (contract, version 2)

The shell injects `window.sapilonNative` at document start, **only on the web host**:

```ts
window.sapilonNative = {
  platform: 'ios',
  version: '2',
  methods: string[],                                      // what this shell answers
  call(method: string, params?: object): Promise<unknown>, // rejects Error('unsupported') for unknown methods
  on(event: 'appState' | 'openUrl', handler): () => void, // shell → page events; returns unsubscribe
}
```

| Method          | Params                                                                                                              | Result                                                                        |
| --------------- | ------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------- |
| `haptic`        | `{ kind: 'light' \| 'medium' \| 'heavy' \| 'soft' \| 'rigid' \| 'selection' \| 'success' \| 'warning' \| 'error' }` | `null`                                                                        |
| `openExternal`  | `{ url }` (http, https, mailto, tel, sms)                                                                           | `null`                                                                        |
| `signIn`        | `{ authorizeUrl }`                                                                                                  | `{ session: 'cookie' }` (native screen), `{ callbackUrl }` (sheet), or `null` |
| `booting`       | `{}`                                                                                                                | `null` — the page will report `ready` or ask for `signIn`                     |
| `ready`         | `{}`                                                                                                                | `null` — signed in and on screen; the shell shows the web view                |
| `signedOut`     | `{}`                                                                                                                | `null` — the shell clears the site's data and shows its sign-in screen        |
| `share`         | `{ url?, text?, title? }`                                                                                           | `{ completed }`                                                               |
| `requestReview` | `{}`                                                                                                                | `null` — iOS decides whether the rating prompt shows                          |
| `info`          | `{}`                                                                                                                | `{ platform, version, methods, appVersion, build, webHost, channel }`         |

Events: `appState` (`{ state: 'active' | 'background' }`) and `openUrl` (`{ url }` — a link that
opened the app while it ran; a page that listens routes it without a reload).

On the web side use the typed helpers in `@internal/lib` (`isNativeShell`, `haptic`, `share`,
`requestAppReview`, `onNative`, `nativeInfo`, `openExternal`) — never `window.sapilonNative`
directly in feature code. Every helper is a no-op (or does the browser thing) outside the shell:
**a web app that ignores the shell is a correct web app.**

## Haptics

The kit already plays them — toggles, tab changes, long presses, destructive confirms, a refused
submit, success/warning/error toasts. Add `haptic(kind)` in feature code only for a state change the
person caused that the kit doesn't see (a drag dropped, a timer finished on tap). Never for
decoration, never more than one per gesture.

## Sign-in and sign-out

**Sign-in is native** (the shell's `SignIn/` screen): it posts to the app's own api
(`/api/auth/password` and friends), which answers with the `HttpOnly` refresh cookie and no token;
the shell hands that cookie to the web view, and the web app's `_internal` sign-in turns it into a
session with `/auth/refresh`. So:

- **Never build a sign-in page in the web app for the shell**, and never call the sign-in routes
  from the page — `_internal`'s `startLogin` already hands sign-in to the shell.
- **Logging off must end in `endSession()`** (the app's `logout()` does) — that is what tells the
  shell to clear the site's data and show its sign-in screen.
- **The shell never reads, stores, logs or forwards a token or a password.** Don't add Keychain
  storage, a `UserDefaults` cache or logging to `SignIn/`; iOS Password AutoFill saves passwords.
  Never read a cookie's value in Swift — the build's smoke check refuses it.
- "Sign in another way" (the system sheet) remains for providers the native screen doesn't show.
  Google appears in the app only when Sign in with Apple is set up too (Apple guideline 4.8).

## What you cannot do here

**You cannot build, run or test the iOS app on the Build Server** — it needs a Mac with Xcode. Do
not try (`xcodebuild`, `swift build`, `xcrun` are not available). Say so, and point to the
project's iOS area in the Explorer: **Publish** builds it on a hosted Mac and sends it to TestFlight
or the App Store, and **iOS App** has the steps for building on the owner's own Mac. You can still read and edit
Swift under `App/`; keep changes small and explain what to look at after building.
