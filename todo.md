# Your tasks (Main Operator)

Only steps nobody else can take. Workers and the Orchestrator do the rest. Tick a box when done and tell the Orchestrator.

## Now: blocks the build

- [ ] **Confirm your iPhone runs iOS 26 or later.** Why: the app's minimum is iOS 26. Settings → General → About → iOS Version.
- [ ] **Register the App ID.** Why: App Store Connect needs it before the app exists, and pushes need its capability.
      developer.apple.com → Certificates, Identifiers & Profiles → Identifiers → **+** → App IDs → App.
      Team `G42DG8HWAK` · Description "Command Center" · Bundle ID (explicit) `de.grekko.commandcenter` · tick **Push Notifications** · Register.
- [ ] **Create the app in App Store Connect.** Why: the API can't create apps, and TestFlight needs one.
      appstoreconnect.apple.com → Apps → **+** → New App · iOS · Name "Command Center" (if taken: "Command Center GI") · language German or English · Bundle ID `de.grekko.commandcenter` · SKU `command-center-ios` · Full Access.
- [ ] **Create the APNs key and save it.** Why: the Command Center needs it to send App Pushes and update the Needs-you Card. Apple shows the download only once.
      developer.apple.com → Keys → **+** → name "Command Center APNs" → tick **Apple Push Notifications service (APNs)** → Configure: environment **Sandbox & Production**, Key Restriction **Team Scoped (All Topics)** → Save → Register → **Download**. Note the **Key ID**.
      Then, in this chat, run (replace `KEYID` with the Key ID):
      `! mkdir -p ~/.apns && mv ~/Downloads/AuthKey_KEYID.p8 ~/.apns/ && chmod 700 ~/.apns && chmod 600 ~/.apns/AuthKey_KEYID.p8`
      Never paste the key's content into chat.

## Later: the Orchestrator will ask

- [ ] **Approve the Command Center Handoff** on the Command Center card. Why: the server side (APNs sender, device registration, push payloads, Needs-you Card, Pushover cutover, Access session 30 days) belongs to that Project.
- [ ] **Approve the Specification** (Stage of the iOS Blueprint). Why: Implementation starts only after your OK.
- [ ] **Install TestFlight on your iPhone and accept the invite** once the first build is up.
- [ ] **Log in once** in the app through Cloudflare Access and **allow notifications** when asked.
- [ ] **Merge approval** for any pull request, by name, once the app is past its first TestFlight build.

## Decided (2026-11-07)

You alone, TestFlight only · Pushover in parallel 7 days, then off for Command Center pushes if App Pushes arrived · whole web UI in the app, App Pushes open the right page · Push Action: Dismiss on Proposals only · one Needs-you Card · push only Needs you entries, one per entry, replaced on change · grouped by Project · team `G42DG8HWAK`, bundle ID `de.grekko.commandcenter` · Access login in the web view, no service token · ~200 characters of text per push · minimum iOS 26 · Blueprint Stages: Specification, Implementation, TestFlight · standing permission for internal TestFlight uploads of this app only. See `GLOSSARY.md` and `docs/adr/`.
