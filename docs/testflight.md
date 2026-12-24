# TestFlight

Internal TestFlight only, for the Main Operator (standing permission for internal uploads; never external testing, never App Store review).

## Readiness

- Version 1.0, build number `git rev-list --count HEAD`, or one above App Store Connect's highest if that is more (set by `bin/testflight`, which tags the commit `testflight/<build>`, local and never pushed).
- `ITSAppUsesNonExemptEncryption` NO (Info.plist via `project.yml`).
- `App/PrivacyInfo.xcprivacy`: no tracking, no collected data, no required-reason APIs.
- Usage strings (`project.yml`, App target `info.properties`): `NSFaceIDUsageDescription` (App Lock) and `NSCameraUsageDescription` (Take Photo in the Session Chat; copy approved 2026-11-30). Notifications and Live Activities need none.
- Icon: the Command Center's worker robot (spec decision 12), an Icon Composer document `App/AppIcon.icon`, plus one Theme Icon per Theme (ADR 0007).
- Release binary without Debug code: `bin/check` scans the Release build, `bin/testflight` runs `bin/release-gate` on the archive before export or upload (its list is `bin/release-gate-list.txt`: add a line with each Debug-only thing).

## Signing

Manual, Apple Distribution certificate (team `G42DG8HWAK`) in a dedicated signing keychain under `~/.appstoreconnect/signing/`. `bin/testflight` finds the keychain as `ASC_KEYCHAIN`, else `ccios.keychain-db`, else the only `*.keychain-db` there; if more than one keychain lives in that folder, set `ASC_KEYCHAIN` in `~/.appstoreconnect/config` or the environment. Profiles "CC-iOS App Store" (`de.grekko.cc-ios`) and "CC-iOS Needs-you Card App Store" (`de.grekko.cc-ios.NeedsYouCard`), made by `bin/make-profiles`.

## Upload

Deploys go through `bin/cc deploy --project`, which runs `bin/deploy` in the Home on a clean, pushed `main` (the Main Operator sets the deploy command in Project Settings). `bin/deploy` reads the newest build in App Store Connect, finds its commit (the `testflight/<build>` tag, else the commit on main's first-parent line whose `git rev-list --count` is the build number) and uploads with `bin/testflight` only if `App`, `NeedsYouCard`, `Shared`, `Packages` or `project.yml` changed since. It then waits with `bin/testflight-wait --testers`, polling every 60 s, until the build is `VALID` and `IN_BETA_TESTING` (up to 75 minutes after an upload, 30 with nothing to upload), and exits non-zero with the state it saw otherwise. With nothing to upload it checks the newest build the same way, so re-running a failed deploy can't pass silently. If the newest build failed processing and it is not HEAD's own commit, it uploads HEAD; if HEAD is that build's own commit, it fails: it won't upload the same commit again. Any new commit (app code or not) makes the next deploy upload HEAD. Or run `bin/testflight` by hand from a clean checkout of main: it uploads the same commit under a new build number (one above the highest in App Store Connect when that is more than the commit count), then run `bin/testflight-wait` as below. A fix to a shimmed Blueprint helper (`bin/deploy`, `bin/testflight`, `bin/asc` and the like) alone makes no commit here, so it doesn't unblock. `bin/deploy --dry-run` only says whether it would upload.

Only to upload by hand (a commit that isn't on main, or HEAD again after a failed build), from a clean checkout of main or a clean detached worktree of the commit:

```
git worktree add -q --detach "$PWD/tmp/tf" <commit> && (cd tmp/tf && bin/testflight)
git worktree remove --force tmp/tf; git worktree prune
```

Limitation: tags are local. A clone without the `testflight/<build>` tag falls back to the commit count, so a build numbered above the count reads as "no commit matches" and `bin/deploy` uploads one extra build.

By hand, write the build's notes to a file and run `bin/testflight-wait --build <n> --notes <file> --testers` (see AGENTS.md "TestFlight"); `--testers` waits for `VALID` and `IN_BETA_TESTING` (testers can install the build), not just until Apple has processed it. To check a build already uploaded, read-only: `bin/testflight-wait --build <n> --testers --timeout 0` (exit 0 and `IN_BETA_TESTING`). `/v1/builds/<id>/betaGroups` can't tell you: it answers 403 (that relationship allows only CREATE and DELETE).
