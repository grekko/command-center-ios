# TestFlight

Internal TestFlight only, for the Main Operator (standing permission for internal uploads; never external testing, never App Store review).

## Readiness (checked 2026-11-07)

- Version 1.0, build number `git rev-list --count HEAD` (set by `bin/testflight`).
- `ITSAppUsesNonExemptEncryption` NO (Info.plist via `project.yml`).
- `App/PrivacyInfo.xcprivacy`: no tracking, no collected data, no required-reason APIs.
- Usage strings: none needed (notifications and Live Activities ask through system prompts without one).
- Icon: the Command Center's red dot on white, 1024 × 1024, no alpha.
- Release binary without Debug code: `bin/check` scans the Release build, and `bin/testflight` scans the archive before it exports or uploads (`bin/check --scan`). In the binaries (app and Card extension): neither Debug log line, no `debugAccess` symbol, none of the defaults keys read in `App/Debug/` that Swift stores as text (over 15 bytes, or also a symbol name; `baseURL` only as WebKit's `loadHTMLString:baseURL:`), and the positive control "Can't reach the Command Center" present. In the source: no Debug key read outside `App/Debug/`, and `project.yml` excludes `Debug*.swift` from Release. A new hook is caught in the binary only through a long key, a log line or a symbol, so the exclusion and the source check carry the rest.

## Signing

Manual, Apple Distribution certificate `2S8KFH6D3N` (team `G42DG8HWAK`, expires 2027-10-29) in `~/.appstoreconnect/signing/elternmonate.keychain-db`. Profiles "CC-iOS App Store" (`de.grekko.cc-ios`) and "CC-iOS Needs-you Card App Store" (`de.grekko.cc-ios.NeedsYouCard`), made by `bin/make-profiles`.

## Upload

From a clean detached worktree of the commit to ship (not `origin/main` while the branch is unmerged):

```
git worktree add -q --detach "$PWD/tmp/tf" <commit> && (cd tmp/tf && bin/testflight)
git worktree remove --force tmp/tf; git worktree prune
```

Then poll `bin/asc GET '/v1/builds?filter[app]=6832003961&sort=-uploadedDate'` until `processingState` is `VALID`.
