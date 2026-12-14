# TestFlight

Internal TestFlight only, for the Main Operator (standing permission for internal uploads; never external testing, never App Store review).

## Readiness

- Version 1.0, build number `git rev-list --count HEAD` (set by `bin/testflight`).
- `ITSAppUsesNonExemptEncryption` NO (Info.plist via `project.yml`).
- `App/PrivacyInfo.xcprivacy`: no tracking, no collected data, no required-reason APIs.
- Usage strings (`project.yml`, App target `info.properties`): `NSFaceIDUsageDescription` (App Lock) and `NSCameraUsageDescription` (Take Photo in the Session Chat; copy approved 2026-11-30). Notifications and Live Activities need none.
- Icon: the Command Center's worker robot (spec decision 12), an Icon Composer document `App/AppIcon.icon`, plus one Theme Icon per Theme (ADR 0007).
- Release binary without Debug code: `bin/check` scans the Release build, `bin/testflight` runs `bin/release-gate` on the archive before export or upload (its list is `bin/release-gate-list.txt`: add a line with each Debug-only thing).

## Signing

Manual, Apple Distribution certificate `2S8KFH6D3N` (team `G42DG8HWAK`, expires 2027-10-29) in `~/.appstoreconnect/signing/elternmonate.keychain-db`. `bin/testflight` finds the keychain as `ASC_KEYCHAIN`, else `ccios.keychain-db`, else the only `*.keychain-db` there; a second keychain in that folder needs `ASC_KEYCHAIN=elternmonate.keychain-db`. Profiles "CC-iOS App Store" (`de.grekko.cc-ios`) and "CC-iOS Needs-you Card App Store" (`de.grekko.cc-ios.NeedsYouCard`), made by `bin/make-profiles`.

## Upload

Deploys go through `bin/cc deploy --project`, which runs `bin/deploy` in the Home on a clean, pushed `main` (the Main Operator sets the deploy command in Project Settings). `bin/deploy` reads the newest build in App Store Connect, finds its commit (the one on main's first-parent line whose `git rev-list --count` is the build number) and uploads with `bin/testflight` only if `App`, `NeedsYouCard`, `Shared`, `Packages` or `project.yml` changed since. It then polls every 30 s for up to 30 minutes until the build is `VALID` and `IN_BETA_TESTING`, and exits non-zero with the state it saw otherwise. With nothing to upload it checks the newest build the same way, so re-running a failed deploy can't pass silently. If the newest build failed processing and HEAD's build number differs from it, it uploads HEAD; if HEAD is that build, it fails: that needs a new commit that changes app code or `bin/testflight`. `bin/deploy --dry-run` only says whether it would upload.

Only to upload a commit that isn't on main, from a clean detached worktree of it:

```
git worktree add -q --detach "$PWD/tmp/tf" <commit> && (cd tmp/tf && bin/testflight)
git worktree remove --force tmp/tf; git worktree prune
```

Limitation: after an upload from a branch, its build number can equal the count of a different commit on `main`, so `bin/deploy` on `main` may skip until the next app change.

By hand, poll `bin/asc GET '/v1/builds?filter[app]=6832003961&sort=-uploadedDate'` until `processingState` is `VALID`.
Then `bin/asc GET /v1/builds/<id>/buildBetaDetail` shows whether the internal group has it: `internalBuildState` `IN_BETA_TESTING`.
`/v1/builds/<id>/betaGroups` can't tell you: it answers 403 (that relationship allows only CREATE and DELETE).
