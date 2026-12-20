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
| `.claude/ios.md`     | Conventions for the coding agent, refreshed at each release             |

## Bootstrap

```bash
IOS_BUNDLE_ID=com.acme.myapp IOS_DISPLAY_NAME="My App" IOS_WEB_HOST=web.myapp.example.com \
IOS_URL_SCHEME=myapp IOS_TEAM_ID=ABCDE12345 IOS_ICON=./icon-1024.png IOS_LAUNCH_COLOR='#ffffff' \
  ./bootstrap.sh ~/projects/my-app/ios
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

Released in lockstep with `api-template`, `web-template` and `workspace-template` — every
template carries the same platform tag. `scripts/smoke.sh` runs where Xcode exists and is
skipped elsewhere.

## Contributing

Bug reports and pull requests are welcome — see [CONTRIBUTING.md](CONTRIBUTING.md) for how
these templates are built and merged downstream, [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md)
for how we treat each other, and [SECURITY.md](SECURITY.md) for reporting a vulnerability
privately.

## License

Source-available under the [Apache License 2.0 with a No-Repackaging Rider](LICENSE).

**You own what you build.** Scaffold anything from this template, including
commercial and closed-source products. You own your project, there is no
source-disclosure obligation, no limit on how you use or sell it, and no
attribution required in your app's UI. That grant is perpetual and irrevocable
for the version you received.

**The one restriction:** you may not redistribute this template itself —
renamed, rebranded, restructured or ported — as a template, boilerplate,
starter kit or project generator. See Section 3 of the Additional Terms in
[LICENSE](LICENSE).

Because of that restriction this is not OSI-approved open source, so please
don't describe it as "Apache-2.0" without qualification. No warranty.
