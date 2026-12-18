# Contributing to ios-template

Thanks for considering a contribution. This is a native iOS shell around a project's web
app: a full-screen `WKWebView` plus the things a phone can do and a page cannot. **Swift
only — no packages, no Node.**

## Local setup

Requires macOS and Xcode.

```bash
git clone https://github.com/farhadjalali/ios-template.git
cd ios-template
IOS_BUNDLE_ID=com.example.dev IOS_DISPLAY_NAME="Dev" IOS_WEB_HOST=example.com \
IOS_URL_SCHEME=dev ./bootstrap.sh /tmp/ios-dev
```

Then open `/tmp/ios-dev/App.xcodeproj` and run. `scripts/smoke.sh` bootstraps a copy and
builds it for the simulator — run it before opening a pull request.

Put your own `DEVELOPMENT_TEAM` in `Config/Local.xcconfig`, which is git-ignored. Never
commit a team id, bundle id or provisioning profile.

## How these templates work

A template is not a library. Nothing installs it — `bootstrap.sh` **copies** it into a new
project, and `upgrade.sh` later 3-way merges template changes into that project. Two
consequences shape every change:

- **`_internal/` is replaced wholesale on upgrade.** Downstream projects cannot keep local
  edits there, so that is where shared behaviour belongs.
- **Everything else is 3-way merged.** A change to a file a project is expected to edit
  (routes, features, config, `README`) becomes a merge conflict in every project on upgrade.
  Keep those changes small and obviously worth the conflict.

So prefer a change that is generic. If something is only true for one project, it belongs
in that project, not here.

## `RFC NNNN` in comments

Comments cite internal design documents as `RFC 0112`, `RFC 0127` and so on — zero-padded
four digits. **Those are private to the maintainers and you will not be able to read them.**
They are kept because they let maintainers trace a line of code to the decision behind it;
nothing in the code depends on them, and you never need one to understand a change.

Real IETF RFCs are cited the normal way, unpadded — `RFC 6749` (OAuth 2.0), `RFC 7636`
(PKCE) — and those are public. If a number is four digits starting with `0`, it is internal.

Please don't add new internal RFC citations in a contribution; describe the reasoning in the
comment instead.

## Pull requests

1. Open an issue first for anything beyond a bug fix, so we can agree it belongs in a
   template before you write it.
2. One concern per pull request.
3. Make sure lint, types and tests pass.
4. Conventional commit subjects: `feat:`, `fix:`, `docs:`, `chore:`, `refactor:`, `test:`.
5. Say what downstream projects will see on their next `upgrade.sh` — especially if the
   change touches a merged (non-`_internal/`) file.

## Reporting bugs

Include the template version (`.base-version` in a generated project, or the tag here), what
you expected, what happened, and the smallest reproduction you can manage. For anything
security-related, follow [SECURITY.md](SECURITY.md) instead of opening an issue.

## Licence

By contributing you agree that your contribution is licensed under the
[MIT License](LICENSE) that covers this repository.
