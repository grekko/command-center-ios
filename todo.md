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

- [ ] **Let the TestFlight setup run** (App Store Connect writes auto mode refuses for Sessions). Why: the first build needs two App Store provisioning profiles (the app and its Needs-you Card extension) and the internal TestFlight group with you in it. Either tell the Orchestrator "approve make-profiles, testflight-group and the upload" so a Worker runs them, or run them yourself in a Session at the repo root (the branch `worktree-build-v1-app-0f25` or `main` once merged):
      `! bin/make-profiles` (creates "CC-iOS App Store" and "CC-iOS Needs-you Card App Store", installs them on this Mac)
      `! bin/testflight-group` (group "Main Operator", all builds, you as tester)
      Then the upload, which the standing permission covers but auto mode still asks for: `! git worktree add -q --detach "$PWD/tmp/tf" HEAD && (cd tmp/tf && bin/testflight); git worktree remove --force tmp/tf`

## Later: the Orchestrator will ask

- [x] **Approve the Command Center Handoff** (approved 2026-11-07, #459) on the Command Center card. Why: the server side (APNs sender, device registration, push payloads, Needs-you Card, Pushover cutover, Access session 30 days) belongs to that Project.
- [x] **Approve the Specification** (Stage of the iOS Blueprint). Why: Implementation starts only after your OK. Approved 2026-11-07 as written.
- [ ] **Install TestFlight on your iPhone and accept the invite** once the first build is up.
- [ ] **Log in once** in the app through Cloudflare Access and **allow notifications** when asked.
- [ ] **Merge approval** for any pull request, by name, once the app is past its first TestFlight build.

## Decided (2026-11-07)

You alone, TestFlight only · Pushover in parallel 7 days, then off for Command Center pushes if App Pushes arrived · whole web UI in the app, App Pushes open the right page · Push Action: Dismiss on Proposals only · one Needs-you Card · push only Needs you entries, one per entry, replaced on change · grouped by Project · team `G42DG8HWAK`, bundle ID `de.grekko.cc-ios` · Access login in the web view, no service token · ~200 characters of text per push · minimum iOS 26 · Blueprint Stages: Specification, Implementation, TestFlight · standing permission for internal TestFlight uploads of this app only. See `GLOSSARY.md` and `docs/adr/`.
