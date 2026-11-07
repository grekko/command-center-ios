Command Center iOS: build v1 of the Companion App to TestFlight

## Goal

v1 of the Main Operator's iPhone Companion App for the Command Center, in TestFlight on their iPhone, working against the live Command Center: the whole web UI through Hotwire Native, App Pushes that open the right page, the Dismiss Push Action on Proposals, and the Needs-you Card on the Lock Screen. Why: Pushover pushes today are too many, open no context, carry no detail and mix with other alerts.

## The plan is agreed: don't reopen it

Read first, in this repo (committed on `main`): `GLOSSARY.md`, `docs/adr/0001`–`0003`, `todo.md` (the Main Operator's own tasks and the full list of decisions). The planning grill with the Main Operator happened in the Orchestrator's Session on 2026-11-07; ask the Orchestrator, not the Main Operator, if something there is unclear.

## How

1. Load the `ios-app-pipeline` skill and follow it, with the Stages agreed for this app: **Specification** (write it, then stop and ask the Main Operator to approve it; tick it in `todo.md` once approved), **Implementation**, **TestFlight**. Design System, Mockups, Audit and Journeys are skipped: the app shows the existing web UI; fold what the spec needs from them into it. XcodeGen as the Blueprint says; the **latest release** of Hotwire Native iOS via SPM (check GitHub `hotwired/hotwire-native-ios` releases; the reference apps pin 1.3.1, which may be older); minimum iOS 26.
2. Commit straight to `main` until the first TestFlight build (Blueprint rule), pushing with `/Users/gregoryigelmund/scm/grekko.command-center/bin/cc push-branch` or a normal `git push` of `main`; after that, draft pull requests.
3. Reference apps, read-only: `~/scm/Krautreporter.krautreporter-ios` and `~/scm/tame-health.headacy-app-ios` (both Hotwire Native 1.3.1; push registration via a bridge component, routing on notification tap, cookie-based login in Headacy's `SceneDelegate`). Copy patterns, not code wholesale.
4. Keep `todo.md` current: add any step only the Main Operator can take, with why and exact steps, and tick done ones. Keep `GLOSSARY.md` and `docs/adr/` current as decisions come up.

## Facts (checked by the Orchestrator on 2026-11-07)

- App Store Connect app "CC-iOS", Apple ID `6832003961`, bundle ID `de.grekko.cc-ios`, team `G42DG8HWAK` (checked via the ASC API). The bundle ID has only In-App Purchase as capability: **switch on Push Notifications** via the ASC API (`bundleIdCapabilities`); if the API key's role refuses, add the portal step to `todo.md` and ask the Main Operator.
- ASC API key and signing: `access` skill, `app-store-connect.md` (`~/.appstoreconnect/`). Never read the `.p8` files. Apple Distribution certificate is in the keychain. Xcode 27.1 and XcodeGen are installed.
- Standing permission from the Main Operator: upload internal TestFlight builds of this app without asking (also to beat the 90-day expiry). Never external testing, never an App Store submission. Create the internal TestFlight group with the Main Operator in it via the API.
- Live Activities: the app needs the Live Activities capability (`NSSupportsLiveActivities`) and a Widget Extension for the Needs-you Card; register push-to-start and update tokens with the server.

## Server side: not yours

The Command Center's part is filed as Handoff Proposal #459 on the Command Center card (Brief: `docs/briefs/handoff-command-center-app-pushes.md` in this repo). It holds the **contract** (endpoints `/native/devices`, `/native/live_activities`, `/native/proposals/:id/dismiss`, `/native/path_configuration/ios.json`, payload keys, `NeedsYouAttributes` content state). Build the app against exactly that contract; note that it was written for bundle `de.grekko.cc-ios` (APNs topic). If you need to change it, don't edit the Command Center repo: tell the Orchestrator what and why. Until the server side is live, test against a local stub of those endpoints and with pushes sent by `xcrun simctl push`.

## Gates

- APNs key at `~/.apns/AuthKey_<KEYID>.p8`: the Main Operator's task in `todo.md`; only the server needs it, so it doesn't block you.
- Live end-to-end checks need Proposal #459 built and deployed. When everything else is done, hand back with what remains and how to check it; write the manual checks to start from the installed TestFlight build (open the app, then what to tap), never from checkout or setup.

## Done when

The Specification is approved by the Main Operator, v1 is built, a TestFlight build is processed (`VALID`) and in the internal group, and the Handback lists: what works, what was checked against the live server and what waits on #459, and the open boxes of `todo.md`.
