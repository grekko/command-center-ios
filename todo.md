# Your tasks (Main Operator)

Only steps nobody else can take. Workers and the Orchestrator do the rest. Tick a box when done and tell the Orchestrator.

## Now: blocks the build

- [x] **Confirm your iPhone runs iOS 26 or later.** (confirmed 2026-11-07) Why: the app's minimum is iOS 26. Settings → General → About → iOS Version.
- [x] **Register the App ID and create the app in App Store Connect.** Done 2026-11-07: "CC-iOS", bundle `de.grekko.cc-ios`, Apple ID 6832003961. Push Notifications on the bundle ID gets switched on by a Worker.
- [x] **Create the APNs key and save it.** (done 2026-11-07: Key ID 379F5C574M, file ~/.apns/AuthKey_379F5C574M.p8, mode 600) Why: the Command Center needs it to send App Pushes and update the Needs-you Card. Apple shows the download only once.
      developer.apple.com → Keys → **+** → name "Command Center APNs" → tick **Apple Push Notifications service (APNs)** → Configure: environment **Sandbox & Production**, Key Restriction **Team Scoped (All Topics)** → Save → Register → **Download**. Note the **Key ID**.
      Then, in this chat, run (replace `KEYID` with the Key ID):
      `! mkdir -p ~/.apns && mv ~/Downloads/AuthKey_KEYID.p8 ~/.apns/ && chmod 700 ~/.apns && chmod 600 ~/.apns/AuthKey_KEYID.p8`
      Never paste the key's content into chat.

- [x] **Let a Worker change the App ID in App Store Connect** (or do it yourself). Why: App Pushes need the Push Notifications capability on `de.grekko.cc-ios`, and the Needs-you Card needs its own App ID `de.grekko.cc-ios.NeedsYouCard`. A Worker tried this through the API on 2026-11-07; auto mode refused the write. Either reply "approve the two ASC writes" to the Orchestrator, or by hand (done 2026-11-07 by the Orchestrator through the API: Push Notifications on, App ID `de.grekko.cc-ios.NeedsYouCard` id QXB35YXM2C):
      developer.apple.com → Certificates, IDs & Profiles → Identifiers → **de.grekko.cc-ios** → tick **Push Notifications** → Save.
      Then **+** → App IDs → App → Description "CC-iOS Needs-you Card", Bundle ID explicit `de.grekko.cc-ios.NeedsYouCard`, no capabilities → Continue → Register.

- [x] **Let the TestFlight setup run.** (done 2026-11-07 by a Worker with your permission in chat: profiles, group "Main Operator", build 1.0 (19) VALID and in the group) Why: the first build needs two App Store provisioning profiles (the app and its Needs-you Card extension), the internal TestFlight group with you in it, and the upload; auto mode refuses these App Store Connect writes for Workers even with your approval in chat. Either run these three in order (any Session; they work from any directory):
      1. `! /Users/gregoryigelmund/scm/command-center-ios/.claude/worktrees/build-v1-app-0f25/bin/make-profiles` (creates "CC-iOS App Store" and "CC-iOS Needs-you Card App Store", installs them on this Mac)
      2. `! /Users/gregoryigelmund/scm/command-center-ios/.claude/worktrees/build-v1-app-0f25/bin/testflight-group` (group "Main Operator", all builds, you as its tester)
      3. `! git -C /Users/gregoryigelmund/scm/command-center-ios/.claude/worktrees/build-v1-app-0f25 worktree add -q --detach /Users/gregoryigelmund/scm/command-center-ios/.claude/worktrees/build-v1-app-0f25/tmp/tf HEAD && (cd /Users/gregoryigelmund/scm/command-center-ios/.claude/worktrees/build-v1-app-0f25/tmp/tf && bin/testflight); git -C /Users/gregoryigelmund/scm/command-center-ios/.claude/worktrees/build-v1-app-0f25 worktree remove --force /Users/gregoryigelmund/scm/command-center-ios/.claude/worktrees/build-v1-app-0f25/tmp/tf` (archives, signs and uploads the branch head)
      If this worktree is gone by then: after the branch is merged into `main`, use `/Users/gregoryigelmund/scm/command-center-ios` in place of the worktree path.
      Or add a Permission Profile allow rule for `bin/asc POST /v1/profiles`, `bin/asc POST /v1/betaGroups`, `bin/asc POST /v1/betaTesters` and `bin/testflight` in this Project, so a Worker can run them (and later uploads, as the standing permission intends).

## Later: the Orchestrator will ask

- [x] **Approve the Command Center Handoff** (approved 2026-11-07, #459) on the Command Center card. Why: the server side (APNs sender, device registration, push payloads, Needs-you Card, Pushover removal, Access session 30 days) belongs to that Project.
- [x] **Approve the Specification** (Stage of the iOS Blueprint). Why: Implementation starts only after your OK. Approved 2026-11-07 as written.
- [x] **Install TestFlight on your iPhone and accept the invite** once the first build is up. (done: the Card Approve device checks ran on TestFlight build 1.0 (95) and NC-18 (b) on 1.0 (116), 2026-11-11, `docs/spec/needs-you-card.md`)
- [x] **Log in once** in the app through Cloudflare Access and **allow notifications** when asked. (done: the Card Approve device checks on build 1.0 (95), 2026-11-11, approved Command Requests #17…#19 from the Needs-you Card, `docs/spec/needs-you-card.md`)
- [x] ~~**Merge approval** for any pull request, by name, once the app is past its first TestFlight build.~~ Dropped 2026-11-11: no pull requests (Stable off); the Orchestrator merges.

## Decided (2026-11-07)

You alone, TestFlight only · Pushover removed at once, no overlap (ADR 0001) · whole web UI in the app, App Pushes open the right page · Push Actions: Approve (first) and Dismiss on Proposals (ADR 0005) · one Needs-you Card · push only Needs you entries, one per entry, replaced on change · grouped by Project (superseded 2026-11-13: App Pushes for system alerts only; ADR 0005 superseded) · team `G42DG8HWAK`, bundle ID `de.grekko.cc-ios` · Access login in the web view, no service token · ~200 characters of text per push · minimum iOS 26 · Blueprint Stages: Specification, Implementation, TestFlight · standing permission for internal TestFlight uploads of this app only. See `GLOSSARY.md` and `docs/adr/`.
