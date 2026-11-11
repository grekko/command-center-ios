# Specification: Companion App v1

Stage 5 of the `ios-app-pipeline` Blueprint. Design System, Journeys, Mockups and Audit are skipped for this app (Brief `docs/briefs/build-v1.md`): it shows the existing Command Center web UI, so the "screens" below are live pages of cc.grekko.de and the only Persona is the Main Operator. There are no Mockups, so the Journey specs have no "Mockup deltas".

Journeys, one file each, criteria ids by prefix:

| Journey | File | Prefix |
|---|---|---|
| Sign in and browse the web UI | `sign-in-and-browse.md` | `SB` |
| Open an App Push | `app-push.md` | `AP` |
| Dismiss a Proposal from its App Push | `dismiss-proposal.md` | `DP` |
| Approve a Proposal from its App Push | `approve-proposal.md` | `PA` |
| Needs-you Card on the Lock Screen and the Apple Watch | `needs-you-card.md` | `NC` |
| Native controls in the web UI (Start in ＋ Task, a Worker's actions) | `native-controls.md` | `NV` |

The server side and the wire format are the contract in `docs/briefs/handoff-command-center-app-pushes.md` (Handoff Proposal #459), including its "Contract additions" section from the server Worker. This spec builds against it unchanged, plus the path configuration in `path-configuration.md`, which the Orchestrator passes to #459.

## Decisions

Recorded defaults; each becomes an ADR or a `project.yml` fact during Implementation.

1. **Hotwire Native iOS 1.3.1 via SPM.** It is the latest release (checked 2026-11-07 on GitHub `hotwired/hotwire-native-ios`: 1.3.1 of 2026-08-14), the same as the reference apps.
2. **Minimum iOS 26**, iPhone only, portrait and landscape, Swift 6 strict concurrency. (Blueprint default is iOS 18; the Main Operator chose 26.)
3. **XcodeGen** `project.yml`; the `.xcodeproj` is git-ignored.
4. **Targets:** app `de.grekko.cc-ios` (display name "CC") and Widget Extension `de.grekko.cc-ios.NeedsYouCard` (the Needs-you Card). Both need their own App Store provisioning profile under manual signing; `bin/testflight` exports both.
5. **A pure Kit package `Packages/CompanionKit`** holds everything that is not UIKit/WebKit glue: push payload parsing, link validation and routing, the native API client (request building, response classification), `NeedsYouAttributes`. `swift test` runs it on macOS in seconds. The app target holds only glue: scene, Navigator, notification delegate, ActivityKit token observation.
6. **Push registration is native, no bridge component** (ADR 0004, written in Implementation). The web UI stays unchanged: the app asks for notification permission itself once the Main Operator is signed in, and posts tokens to `/native/*` with the Access cookie. Trade-off: no in-page "turn on notifications" control; iOS Settings is the place to change it.
7. **Access cookie for native requests:** every native request first reads the cc.grekko.de cookies from `WKWebsiteDataStore.default().httpCookieStore` and sends them, so it carries `CF_Authorization`. Hotwire Native's Navigator does copy them into `HTTPCookieStorage.shared` (1.3.1 source, `Navigator.swift`), but only after a page finishes loading in that process, and a background Dismiss loads no page. A Kit test can't prove this; the manual checks `SB-6` and `DP-7` do.
8. **Where links open:** pages of cc.grekko.de in the app; the Access login (`grekko.cloudflareaccess.com`) in the app's web view; every other link (claude.ai Remote Control links, GitHub) leaves the app through `UIApplication.open`, so claude.ai links reach the Claude app.
9. **Environment:** Debug builds register `sandbox`, Release (TestFlight) builds `production`, set per configuration (`aps-environment` entitlement and a compile flag).
10. **Debug only:** a base-URL override (launch argument `-baseURL http://localhost:4567`) and a local stub of the `/native/*` endpoints plus a page or two, `bin/stub-server` (Ruby stdlib), which logs every request; pushes are sent with `xcrun simctl push` from payload files in `docs/spec/payloads/`. The Release binary contains neither (`bin/check` scans it, `bin/testflight` scans each archive before upload).
11. **Build number** `git rev-list --count HEAD`, version 1.0 (gotcha G-ASC-10). `ITSAppUsesNonExemptEncryption NO`.
12. **App icon:** the Command Center's worker robot (the one beside a Worker Session), as a layered Icon Composer document `App/AppIcon.icon` so iOS draws the Liquid Glass; renders in `design/app-icon/`.
13. **No analytics, no crash reporting** beyond Apple's TestFlight crash reports. Privacy: data stays between the iPhone, Apple's push service and cc.grekko.de.
14. **Language:** English, like the web UI. Every native string in a String Catalog.

## Open questions, defaulted to the recommendation

1. **Ask for notifications when?** After the first page of cc.grekko.de loads signed in (not at first launch, where the Access login is still in front). Default: yes.
2. **Approve and Dismiss need Face ID on a locked iPhone?** Yes: both actions have `.authenticationRequired`. Both change state on a system that starts Workers.
3. **Clear delivered App Pushes once their entry is resolved?** Not in v1: it needs a server change (a background push per resolved entry). A later replacement with the same collapse id replaces it; opening the app does not clear the list. Revisit after the first week of App Pushes.
4. **App icon badge with the Needs you count?** Not in v1: the Needs-you Card shows the count. The contract sends no `badge`.
5. **Pull to refresh** on every page: yes (Hotwire default).
6. **App Pushes while the app is open:** shown as banners all the same (the Main Operator may be on another page).
7. **Failed Approve or Dismiss:** the app posts a local notification saying so, which opens the Proposal's page (`PA-4`, `DP-4`). No silent failure.

## Copy awaiting approval

| Key | Text | Where |
|---|---|---|
| App display name | CC | Home Screen |
| `push.action.approve` | Approve | First button on a Proposal's App Push (added 2026-11-07, awaiting approval) |
| `push.approve.failed.title` | Approve didn't go through | Local notification (added 2026-11-07, awaiting approval) |
| `push.approve.failed.body` | %@. Open to approve it in the app. | %@ = the Proposal's push body (added 2026-11-07, awaiting approval) |
| `push.action.dismiss` | Dismiss | Second button on a Proposal's App Push |
| `push.dismiss.failed.title` | Dismiss didn't go through | Local notification |
| `push.dismiss.failed.body` | %@. Open to dismiss it in the app. | %@ = the Proposal's push body (the title) |
| `card.count` | %d need you / 1 needs you | Needs-you Card count: end of the title row on the Lock Screen, headline on the Apple Watch |
| `card.compact` | %d | Dynamic Island, compact trailing and minimal |
| `error.offline.title` | Can't reach the Command Center | Connection error screen |
| `error.offline.body` | Check your connection, then try again. | Connection error screen |
| `error.retry` | Try again | Connection error screen |
| `lock.unlock`, `lock.reason` | Unlock CC | The App Lock's button and the Face ID prompt's reason (approved 2026-11-08) |
| `NSFaceIDUsageDescription` | CC asks for Face ID after five minutes away, before it shows the Command Center again. | iOS's Face ID permission prompt (approved 2026-11-08) |
| Home Screen Action "Needs you" | Needs you | Long press on the icon (approved 2026-11-08) |
| `shortcut.new-task` | ＋ Task | Long press on the icon (approved 2026-11-08) |
| Extension display name | Needs-you Card | Settings › CC › Live Activities, added in Implementation |

## Approved during Implementation

Specification approved 2026-11-07 as written, with its defaulted questions and copy ("approve spec and the two ASC writes").

2026-11-07: Approve from a push (`approve-proposal.md`, ADR 0005), decided by the Main Operator ("q21 want it"), reversing "Approve never from a push". Its copy awaits approval.

2026-11-08: the copy of the App Lock ("Unlock CC", the Face ID text) and the Home Screen Actions ("Needs you", "＋ Task") approved by the Main Operator, relayed by the Orchestrator.
