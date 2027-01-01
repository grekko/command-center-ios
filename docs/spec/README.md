# Specification: Companion App v1

Stage 5 of the `ios-app-pipeline` Blueprint. Design System, Journeys, Mockups and Audit are skipped for this app: it shows the existing Command Center web UI, so the "screens" below are live pages of cc.grekko.de and the only Persona is the Main Operator. There are no Mockups, so the Journey specs have no "Mockup deltas".

Journeys, one file each, criteria ids by prefix:

| Journey | File | Prefix |
|---|---|---|
| Sign in and browse the web UI | `sign-in-and-browse.md` | `SB` |
| Open an App Push | `app-push.md` | `AP` |
| Needs-you Card on the Lock Screen and the Apple Watch | `needs-you-card.md` | `NC` |
| Native controls in the web UI (Start in ＋ Change Request, a Worker's actions) | `native-controls.md` | `NV` |
| Move between Projects, Chats and Settings (the Tab Bar) | `tab-bar.md` | `TB` |

## Contract with the Command Center

What the Command Center (`~/scm/grekko.command-center`) serves the app today, checked against its `config/routes.rb` (`namespace :native`), `app/controllers/native/*`, `app/controllers/concerns/main_operator_writes.rb` and `app/models/companion_app/` (`apns.rb`, `device.rb`, `needs_you_card.rb`, `app_push.rb`; `CompanionApp::*`, its ADR 0053) on 2026-12-11; the layout's `nav.main`, `data-low-quota` (`8ab60e41`, 2026-12-20) and hidden headline (`94873f41`, 2026-12-18), checked 2026-12-30; the Session Chat's Needs you entries (`_needs_you_entry.html.erb`, `app/models/needs_you/entry.rb`) on 2026-12-30 against `4da610cc`, `568c9307`, `a130c15d`, `52f84c40`, `8cb25b58`. The server code is the source; when it changes, change this section in the same Improvement. Never edit that repo from here: a change goes to the Command Center as a Handoff. Payload shapes live in their Journeys: App Push in `app-push.md` "Payload", the Needs-you Card's content state in `needs-you-card.md` "Contract" (and `top_approve` there, NC-11), the path configuration's rules in `path-configuration.md`.

### Requests

Every write is a `POST` with `Content-Type: application/json` (an empty body is `{}`); anything else answers 415. Every write needs the Main Operator's Access proof (below), else 403 `{error}`. Order: `MainOperatorWrites` is prepended, so a write without the proof gets 403 before 415; the two Card approves skip it and check the JWT themselves, after 415, and `command_requests/:id/approve` looks the id up first (404 before 403). 422 `{error}` is bad or missing input. The app treats a 3xx, 401 or 403 that is not JSON, or an answer from another host, as an expired Access session (`NativeAPI.classify`, SB-8).

| Request | Body | Answers |
|---|---|---|
| `POST /native/devices` | `apns_token`, `environment` (`sandbox`\|`production`), `model` (`iPhone`\|`iPad`, NC-21), `live_activity_ids` (the Cards running on the device, `[]` for none, NC-17), `push_to_start_token` (optional) | 204. Upsert per `apns_token`. Only the Card Device's `live_activity_ids` drop a Card the server holds (ADR 0008). |
| `POST /native/live_activities` | `activity_id`, `push_token` (the update token of a running Card) | 204, also when ignored: a token from a device that isn't the Card Device gets the Card's end push instead (ADR 0008). 422 when `push_token` isn't hex. No environment: the Card Device's (none: the most recently updated device's, else `production`, `Native::LiveActivitiesController#create`); the end push to a Card not on the Card Device uses that device's own. |
| `POST /native/command_requests/:id/approve` | `digest` (from `top_approve`, NC-12) | 204 approved; 409 already decided; 403 Access proof missing or Card Approve switched off on the server (`config.x.card_approve`); 404 unknown id; 422 didn't go through. |
| `POST /native/sessions/:session_id/approve` | `digest` | 204 answered "Yes"; 409 no longer waits on that prompt, or already approved (two taps answer once); 403 as above; 404 unknown Session; 422 bad or missing input, didn't go through (the answer couldn't be given; `{error}` says why), `it waits on another call than the Card showed; answer it in the Screen View`, or `the Card can't check what its prompt asks; answer it in the Screen View`. Every refusal is logged with its request id (`Native::CardApprovesController`). |
| `GET /native/path_configuration/ios_v1.json` | | The rules of `path-configuration.md`. The older `ios.json` (builds before `7329e29`) was dropped on 2026-11-24 (Command Center `ec011820`). |

How the app reads the approves' answers: `needs-you-card.md` NC-19.

### Low Quota Mode

2026-12-20 (Handoff to the Command Center, not built yet): the layout's `nav.main` carries `data-low-quota="on"` while its Low Quota Mode (ADR 0065) is on and no such attribute while off, on every page. The app posts it with the tabs after every Turbo render and shows the Low Quota Label (`tab-bar.md`, TB-21). Until the Command Center serves it, the app shows no label.

### The Needs you page

`GET /needs_you` (Command Center merge `c734bd50`, compact list since `d5051488`, 2026-12-23; `NeedsYou::EntriesController#index`, `app/views/needs_you/entries/index.html.erb`): one line for everything that needs the Main Operator (entries, alerts, failed Auto Deploys), grouped by Project under a plain heading (no link). It is the root of the Needs you tab (`tab-bar.md`, TB-18); no path-configuration rule (only `.*`). It morph-refreshes within about a second of a line opening or closing, every 15 s (`NeedsYouPageChannel::REFRESH_EVERY`) and once after every (re)connect. What a line opens depends on the kind (`needs_you/entries/index.html.erb`, `dashboard/needs_you/_*.erb`): a Needs you entry's or a refused GitHub review's line opens its detail, `/needs_you/popovers/<id>`; a Command Approval Request's line opens its Session's chat, and an "i" button its detail (the line itself, once that Session is gone); a failed Auto Deploy's `/projects/<id>`; the alerts of the Mac have no link. Go with, Decline, Pick and Dismiss are in an entry's detail, with "Open its Session Chat ›". An answer pops the detail and the list reloads (`back_to_needs_you_page`, `recede_or_redirect_with_flash`); a refused one stays in the detail (`refuse_send`). A Command Approval Request's Approve or Decline always pops, also when refused (`command_approval_requests_controller.rb`, `back`). Every address that starts with `/needs_you/` belongs to the Needs you tab when it comes from outside the app (`TB-7`, `TB-18`). Accessible names: h1 "Needs you"; empty state "Nothing needs you"; each entry a section "Needs you: <sentence>"; buttons "Go with the recommendation: …", "Decline the recommendation: …", "Pick: …", "Decline every option: …", "Dismiss: …", "Copy the command", "Decline to run: <command>"; "Open its Session Chat ›". The last two belong to a step only the Main Operator can do in their own terminal (Command Center merge `b1a2cecb`, 2026-12-16; the Session Chat renders it the same): a `<code>` holds `cd <dir> && <command>` (`<command>` alone without a directory), and the card has Decline only, no Go with. "Copy the command" shows "Copy", then for 2 s "Copied" or "Copy failed"; on failure the command text is selected. `bin/stub-server` plays the page with three entries of two Sessions, the second an options card, the third such a command. It plays the page before the compact list (heading links, the buttons on the list); the one `/needs_you/popovers/` page it serves is the Command Approval Request's.

### Bridge Components

`form` and `menu` (`native-controls.md` NV-1…8), and `composer`, the Session Chat's Composer (NV-9…16), whose messages are the contract in the header comment of the Command Center's `app/javascript/controllers/bridge/composer_controller.js`: `connect` `{sessionId, placeholder, commands}` (`commands`: `[{name, hint, description, project}]`, `hint` and `description` may be null; the app reads a missing one as none; since 2026-12-12 (Command Center `7a272a8f`, `5343449f`) `project` is true for the Project's own skills, false for user-level ones, and absent (`null` on the page) for Claude Code's commands, which reads as false, and the list comes in that order: Project skills, user-level skills, built-ins; NV-21), the reply `{text, images: []}`, `sent` `{ok}` (`ok: true` also for a send the Send Queue holds), and `edit` `{text}` from the page when the Send Queue's Edit takes a queued send back (NV-17; agreed with the Command Center via Handoff, 2026-11-27). Since 2026-12-10, `jump-menu`, the Jump Menu on the dashboard (NV-23…27): the dashboard's `bridge--jump-menu` element sends `connect` `{items: [{title, id}]}`, one item per Project card in the dashboard's order (`title` the Project's name, `id` the card's DOM id, `dom_id(project)`, which each card's `<section>` carries), and sends it again when the list changes after a morph; the app replies to `connect` with `{id}` and the page scrolls that card, animated, to right below the navigation bar (agreed with the Command Center via Handoff #1667, 2026-12-10). The Chats page (`/chats`, NV-28…31) sends the same `connect` with one item per Project whose group on that page holds an Orchestrator row (its current Orchestrator is a live Session), in the dashboard's order (`title` the Project's name, `id` `dom_id(project)`), and on the reply `{id}` opens that Project's current Orchestrator's Session Chat with a Turbo visit to `/sessions/<id>/chat`, which the app pushes in the Chats tab (TB-2); an Orchestrator gone since does nothing (the Command Center's `351ea93c` of 2026-12-10). A change to their names or data is agreed with the Command Center first.

### Auth

- **Access cookie.** The app logs in through Cloudflare Access in its web view (ADR 0002) and `NativeClient` sends that store's cookies with every native request, so each carries `CF_Authorization` (Decision 7). Cloudflare Access turns it into the `Cf-Access-Jwt-Assertion` header, and since the Command Center's commit `a0090d5b` (2026-11-17, its architecture W3, `MainOperatorWrites`) every non-GET without a valid one answers 403, also from localhost. The Card's two approves check the same JWT themselves. The Access session lasts 730 h, Cloudflare's maximum (set 2026-11-07 in Cloudflare, not in the server code).
- **`cc_device` cookie** (NC-22, ADR 0008): the device's APNs token as lowercase hex, set in the web views' cookie store at every launch, so every page and `/native/*` request names the device. Dashboard Settings reads it to pick the Card Device; `/native/live_activities` reads it to ignore a Card that isn't on the Card Device. The app queues Card reports until the cookie snapshot for the request contains this identity; before the APNs callback, a saved cookie is sufficient.
- No CSRF token: the JSON-only rule stands in for it (a cross-site form can't send JSON without a preflight the server never answers).

### APNs

- Topic `de.grekko.cc-ios` (App Pushes), `de.grekko.cc-ios.push-type.liveactivity` (the Card, `apns-push-type: liveactivity`), team `G42DG8HWAK`.
- Debug builds register `sandbox`, Release (TestFlight) builds `production` (Decision 9); the server sends to that host per device.
- Tokens (device, push-to-start, update) go as lowercase hex.
- "Gone" is APNs answering 410, `BadDeviceToken` or `DeviceTokenNotForTopic` (`CompanionApp::Apns.gone?`). What the server then does depends on the token:
  - An App Push answered gone deletes the device (`CompanionApp::Device#delivered`), and with it the Card Device flag. The app registers again on every launch (upsert), so a live device comes back on its next launch.
  - A push-to-start answered gone clears that device's `push_to_start_token` and its Card Device flag; the row stays (`CompanionApp::NeedsYouCard.sync`). The next launch posts the token again, but the Card Device must be picked again in Dashboard Settings.
  - An update token answered gone ends the server's Card row, and the next sync starts a new Card (`CompanionApp::NeedsYouCard.sync`).
- The server signs with `~/.apns/AuthKey_<KEYID>.p8`, in production only. Without that file it sends nothing, neither a Card push (start, update, end) nor an App Push (`CompanionApp::Apns.configured?`), and the app can't tell; registering (`POST /native/devices`) still works (`Native::DevicesController#create`).
- While the file is missing and a device is registered, Needs you lists the entry `push_key_missing` ("Command Center · iPhone gets no pushes", "The APNs key file is missing"). It goes away once the file is there and is never pushed (not in `ALERT_KINDS`; `CompanionApp::Apns.key_missing?`).
- The Card's pushes (start by push-to-start, update, end) are the server's alone (NC-7); the app queues the latest update token when `pushTokenUpdates` yields it and on every rotation, then posts it when `cc_device` is ready (NC-3, NC-22).

## Decisions

Recorded defaults.

1. **Hotwire Native iOS 1.3.2 via SPM.** It is the latest release (1.3.2 of 2026-12-24 ignores messages from embedded frames in its own handlers; 1.3.1 of 2026-08-14 before).
2. **Minimum iOS 26**, iPhone and iPad (ADR 0011; iPhone without upside down, iPad in all four orientations), Swift 6 strict concurrency. (Blueprint default is iOS 18; the Main Operator chose 26.)
3. **XcodeGen** `project.yml`; the `.xcodeproj` is git-ignored.
4. **Targets:** app `de.grekko.cc-ios` (display name "CC") and Widget Extension `de.grekko.cc-ios.NeedsYouCard` (the Needs-you Card). Both need their own App Store provisioning profile under manual signing; `bin/testflight` exports both.
5. **A pure Kit package `Packages/CompanionKit`** holds everything that is not UIKit/WebKit glue: push payload parsing, link validation and routing, the native API client (request building, response classification), `NeedsYouAttributes`. `swift test` runs it on macOS in seconds. The app target holds only glue: scene, Navigator, notification delegate, ActivityKit token observation.
6. **Push registration is native, no bridge component** (ADR 0004, written in Implementation). The web UI stays unchanged: the app asks for notification permission itself once the Main Operator is signed in, and posts tokens to `/native/*` with the Access cookie. Trade-off: no in-page "turn on notifications" control; iOS Settings is the place to change it.
7. **Access cookie for native requests:** every native request first reads the cc.grekko.de cookies from `WKWebsiteDataStore.default().httpCookieStore` and sends them, so it carries `CF_Authorization`. Hotwire Native's Navigator does copy them into `HTTPCookieStorage.shared` (1.3.1 source, `Navigator.swift`), but only after a page finishes loading in that process, and the Card's Approve, running in the background, loads no page. A Kit test can't prove this; the manual checks `SB-6` and `NC-18` (a) (the watch approved while the iPhone was locked) do.
8. **Where links open:** pages of cc.grekko.de in the app; the Access login (`grekko.cloudflareaccess.com`) in the app's web view; every other link (GitHub, a Stray Session's claude.ai Remote Control link, the only Remote Control link left since the Command Center's Session Chat) leaves the app through `UIApplication.open`, so claude.ai links reach the Claude app.
9. **Environment:** Debug builds register `sandbox`, Release (TestFlight) builds `production`, set per configuration (`aps-environment` entitlement and a compile flag).
10. **Debug only:** a base-URL override (`xcrun simctl spawn <udid> defaults write de.grekko.cc-ios baseURL http://localhost:<port>`) and a local stub of the `/native/*` endpoints plus a page or two, `bin/stub-server` (Python standard library), which logs every request; pushes are sent with `xcrun simctl push` from payload files in `docs/spec/payloads/`. The Release binary contains neither (`bin/check` scans it, `bin/testflight` scans each archive before upload).
11. **Build number** `git rev-list --count HEAD`, or one above App Store Connect's highest if that is more; `bin/testflight` tags the commit `testflight/<build>` (local, not pushed) and `bin/deploy` finds a build's commit by that tag, else by commit count. Version 1.0 (gotcha G-ASC-10). `ITSAppUsesNonExemptEncryption NO`.
12. **App icon:** the Command Center's worker robot (the one beside a Worker Session), as a layered Icon Composer document `App/AppIcon.icon` so iOS draws the Liquid Glass; renders in `design/app-icon/`.
13. **No analytics, no crash reporting** beyond Apple's TestFlight crash reports. Privacy: data stays between the iPhone, Apple's push service and cc.grekko.de.
14. **Language:** English, like the web UI. Every native string in a String Catalog.

## Open questions, defaulted to the recommendation

1. **Ask for notifications when?** After the first page of cc.grekko.de loads signed in (not at first launch, where the Access login is still in front). Default: yes.
2. **The Card's Approve needs Face ID on a locked iPhone?** Yes: `.requiresAuthentication` (ADR 0006). It changes state on a system that runs commands.
3. ~~**Clear delivered App Pushes once their entry is resolved?** Not in v1: it needs a server change (a background push per resolved entry). A later replacement with the same collapse id replaces it; opening the app does not clear the list. Revisit after the first week of App Pushes.~~ Closed 2026-11-15: since 2026-11-13 App Pushes are rare system alerts, each sent once without a collapse id (Command Center ADR 0019), so there is no stream of stale pushes to clear. 2026-12-03: a system blocker now repeats every 30 minutes (titled "Still: <title>" since 2026-12-04) and ends with a "Cleared: <title>" push, still without a collapse id (the server sends none), so the question stays closed.
4. **App icon badge with the Needs you count?** Not in v1: the Needs-you Card shows the count. The contract sends no `badge`.
5. **Pull to refresh** on every page: yes (Hotwire default).
6. **App Pushes while the app is open:** shown as banners all the same (the Main Operator may be on another page).
7. **Failed Approve on the Card:** the app posts a local notification saying so, which opens the entry's page (`NC-13`). No silent failure.

## Copy awaiting approval

| Key | Text | Where |
|---|---|---|
| App display name | CC | Home Screen |
| `push.approve.failed.title` | Approve didn't go through | Local notification after a failed Approve on the Card (added 2026-11-07, awaiting approval) |
| `push.approve.failed.body` | %@. Open to approve it in the app. | %@ = the Card's `top_body` (added 2026-11-07, awaiting approval) |
| `card.count` | %d need you / 1 needs you | Needs-you Card count: end of the title row on the Lock Screen, headline on the Apple Watch |
| `card.compact` | %d | Dynamic Island, compact trailing and minimal |
| `error.offline.title` | Can't reach the Command Center | Connection error screen |
| `error.offline.body` | Check your connection, then try again. | Connection error screen, no answer at all |
| `error.down.body` | Your connection works, but the Command Center doesn't answer. | Connection error screen, status 502-504 or 520-530 (title `error.offline.title`) |
| `error.gone.title` / `error.gone.body` | This page is gone / What it showed has ended or was removed. | Connection error screen, status 404 or 410 |
| `error.server.title` / `error.server.body` | The Command Center had an error / It answered with error %lld. Try again in a moment. | Connection error screen, any other status |
| `error.retry` | Try again | Connection error screen |
| `lock.unlock`, `lock.reason` | Unlock CC | The App Lock's button and the Face ID prompt's reason (approved 2026-11-08) |
| `NSFaceIDUsageDescription` | CC asks for Face ID after five minutes away, before it shows the Command Center again. | iOS's Face ID permission prompt (approved 2026-11-08) |
| `NSCameraUsageDescription` | CC uses the camera when you take a photo to send to a Session. | iOS's camera permission prompt, on Take Photo in the Session Chat (added 2026-11-27, approved 2026-11-30) |
| `composer.photo` | Add Photo | The Composer's photo button, for VoiceOver (added 2026-11-28, approved 2026-11-30) |
| `composer.photoLibrary`, `composer.takePhoto` | Photo Library, Take Photo | The photo button's menu in the Composer (added 2026-11-28, approved 2026-11-30) |
| `composer.commands` | Commands | The slash command list above the Composer's bar, its name for VoiceOver (added 2026-11-29, awaiting approval) |
| `composer.commandProject` | This Project | The mark on the Project's own skills in the slash command list, shown in capitals and read by VoiceOver (added 2026-12-12, approved 2026-12-12) |
| `composer.removePhoto` | Remove Photo | The ✕ on a photo's thumbnail in the Composer, for VoiceOver (added 2026-11-28, approved 2026-11-30) |
| `jumpMenu.button` | Jump to Project | The Jump Menu's button on the dashboard, for VoiceOver (added 2026-12-10, approved 2026-12-10) |
| `jumpMenu.button.chats` | Open Orchestrator Chat | The Jump Menu's button on Chats, for VoiceOver (NV-30; added 2026-12-10, approved 2026-12-10) |
| Home Screen Action "Needs you" | Needs you | Long press on the icon (approved 2026-11-08) |
| `shortcut.new-task` | ＋ Change Request | Long press on the icon (approved 2026-11-23; was ＋ Task, approved 2026-11-08) |
| Tab titles | the web's link texts; before the first page: Epics, Needs you, Projects, Chats, Settings | The Tab Bar (TB-19; Epics first and Consumption out of the bar by the Main Operator's chat of 2026-12-28; the four approved as app copy on 2026-12-10, Needs you awaiting approval since 2026-12-16) |
| Extension display name | Needs-you Card | Settings › CC › Live Activities, added in Implementation |

## Approved during Implementation

Specification approved 2026-11-07 as written, with its defaulted questions and copy ("approve spec and the two ASC writes").

2026-11-07: Approve from a push (`approve-proposal.md`, ADR 0005), decided by the Main Operator ("q21 want it"), reversing "Approve never from a push". Its copy awaits approval.

2026-11-08: the copy of the App Lock ("Unlock CC", the Face ID text) and the Home Screen Actions ("Needs you", "＋ Task") approved by the Main Operator, relayed by the Orchestrator.

2026-11-13: the Journeys "Approve a Proposal from its App Push" (`PA`) and "Dismiss a Proposal from its App Push" (`DP`) removed with their buttons: on 2026-11-11 the Main Operator decided only Needs you entries push, and the Command Center stopped sending Proposal pushes (its ADR 0019). ADR 0005 is superseded.

2026-11-15: App Pushes for system alerts only (low disk, memory pressure, reconcile failing, a Session stopped on an API error), each sent once, with sound, no collapse id or `thread-id`, following the Command Center's change of 2026-11-13 (its ADR 0019). `app-push.md` drops AP-5 and AP-6; the test payloads are now `low-disk.apns` and `api-error.apns`; the glossary's **App Push** now means what the Command Center's `GLOSSARY.md` says. Approved by the Main Operator as an Improvement, relayed by the Orchestrator.

2026-11-23: the Home Screen Action "＋ Task" renamed "＋ Change Request", after the Command Center renamed its button (its ADR 0037, 2026-11-20); approved by the Main Operator with the Improvement ("approve 951 and 996").

2026-11-27: the Command Center's Session Chat (its ADR 0040). A managed Session's Needs-you Card entry and API error App Push open its Session Chat in the app; Remote Control links remain only on a Stray Session's row and push (decision 8, `SB-5`, `NC-6`, `app-push.md`; payloads `api-error.apns` with the chat's `path`, `api-error-stray.apns` with `url`). New: `SB-29` (the chat is pushed), `SB-30` (its photo button; the camera permission text `NSCameraUsageDescription`), `SB-31` (Discuss from a Proposal's sheet). An Improvement approved by the Main Operator, relayed by the Orchestrator.

2026-11-28: photos from the Composer (the Command Center's native Session Chat plan, stage 3). New: `NV-19` (the photo button, Photo Library and Take Photo, up to 5 photos as scaled-down JPEGs), `NV-20` (its manual check); `NV-11` covers photos; `SB-30` now points at `NV-19`. Its four strings were approved on 2026-11-30 (below). An Improvement approved by the Main Operator, relayed by the Orchestrator.

2026-12-01: only Dashboard Settings is a short Popover (the Command Center's rule `^/popovers/dashboard-settings(\?|$)`). Rewritten: `SB-13`, `SB-14`.

2026-11-30: the camera permission text (`NSCameraUsageDescription`) and the photo button's four strings (`composer.photo`, `composer.photoLibrary`, `composer.takePhoto`, `composer.removePhoto`) approved by the Main Operator ("I approve the camera text and the photo strings"), relayed by the Orchestrator. `composer.commands` still awaits approval.

2026-11-30: the app catches up with the Command Center's pushed Popovers and pages (its 5cdd0b0c, faba72b2, c934e1a1; Improvement approved by the Main Operator). Rewritten: `SB-28` (a Change Request's page pushed inside the Change Requests sheet, no web dialog). New: `SB-32` (the Backlog page and its Popover pages) and `SB-33` (the Proposal Page from a Proposal Link in the chat).

2026-12-03: the app catches up with the Command Center's system blocker pushes (its `c52c5eab`, `f4675666`, `fb65dbce`; `app-push.md` "Payload", payloads `blocker.apns`, `blocker-still.apns`, `blocker-cleared.apns`), the Card Approve's two new 422s (its `2b2f8148`, `239d48d8`, `ccf1dfa5`, `b9c280d2`; the table above, NC-13) and the move of the server files to `app/models/companion_app/` (its `02bfed80`). The contract cites method names instead of line numbers. No change to what the app does. An Improvement approved by the Main Operator.

2026-12-03: the app catches up with the Session Chat's Needs you entries and Needs you list (Command Center ADR 0051; checked against its `34615392`), and with Discuss, which now stays on the page it was sent from (`fcfaada6`). An Improvement approved by the Main Operator, relayed by the Orchestrator. New: `SB-34` (the chat's entries), `SB-35` (the list). Rewritten: `SB-31` (Discuss in a Proposal's sheet shows the notice on the dashboard), `SB-33` (Discuss stays on the Proposal Page). `NV-9` records an open Composer gap.

2026-12-04: the app catches up with the Needs you entries' Dismiss, Go with and Decline (each types a line into the Session before the entry closes; a refusal stays in the card, a gone pane closes the entry with a notice; the Command Center's `e087193f`, `e0ab6309`, `4372a2cd`) and with the blocker pushes' new titles `Still: <title>` and `Cleared: <title>` (`3f5ce008`, `f3fae535`, `ff499455`, `8aa8b9b5`; `app-push.md`, payloads `blocker-still.apns`, `blocker-cleared.apns`). Rewritten: `SB-34`, `SB-35`. The contract was checked against those commits on 2026-12-04. An Improvement approved by the Main Operator.

2026-12-10: the Tab Bar (`tab-bar.md`, `TB`; ADR 0009; glossary **Tab Bar**) approved by the Main Operator as written: Projects (`/`), Chats (`/chats`, live managed Sessions only), Settings (`/settings`, Dashboard Settings only); hidden on pushed pages; iPhone-only on the iPad. The tab titles (`tab.projects`, `tab.chats`, `tab.settings`) approved with it. The Command Center's part goes as a Handoff.

2026-12-10: the Jump Menu on the Projects tab (`native-controls.md` NV-23…27, Bridge Component `jump-menu` in the contract above, glossary **Jump Menu**, copy `jumpMenu.button` "Jump to Project"), grilled and approved by the Main Operator in its Worker's chat ("approve the spec"). Built after the Tab Bar; the Command Center's part goes as a Handoff.

2026-12-10: the app catches up with three Command Center changes of 2026-12-05 and 06: Discuss opens the Discussion Worker's chat (`0ee56200`, `7ec366f7`, `4e650c61`), the Map linked from Settings (`6fb477d4`, `4d0835d7`, `dd7b69bc`) and the Needs you list's own notice (`fb749361`, `5e9c1c5b`, `59a06354`, `ab7963bd`). Rewritten: `SB-22`, `SB-29`, `SB-31`, `SB-33`, `SB-35`, `NV-9`; new: `SB-36`. An Improvement approved by the Main Operator.

2026-12-10: the Jump Menu on the Chats tab (`native-controls.md` NV-28…31: Projects whose Orchestrator runs, a tap opens its Session Chat; copy `jumpMenu.button.chats` "Open Orchestrator Chat"), approved by the Main Operator in its Worker's chat ("approve the spec, go with Open Orchestrator Chat"). The Command Center's part goes as a Handoff.

2026-12-10: the Dashboard Settings sheet removed, since the Settings tab holds it: the half-height rule `^/popovers/dashboard-settings(\?|$)`, the user-agent marker `CC-iOS tab-bar` and the stub's second dashboard (the Command Center's `2217b389` drops its side). Removed: `SB-14`, `TB-16`. Rewritten: `SB-13`, `SB-26`, `SB-27`, `SB-36`, `NC-23`. An Improvement approved by the Orchestrator.

2026-12-11: the app catches up with the Command Center's changes of 2026-12-10 and 11: Needs you entries show their detail open (`bed523d5`, `30ca214a`), low disk and memory pressure alerts come per Machine (`c3db7634`, `e1813b7e`), Claude Code is the only Harness (its ADR 0058; `565177c5`, `a3f79a0d`, `c00d6c06`, `01005c5c`), Settings is regrouped (`1ebf99ad`, `f1fb71c7`) and the Chats page sends the Jump Menu its Orchestrators (`351ea93c`). Rewritten: `SB-34`, `NV-11`, `NV-21`, `NV-28`, `tab-bar.md`'s Settings row, `app-push.md` "Payload"; new payload `low-disk-satellite.apns`. No change to what the app does. An Improvement approved by the Orchestrator.

2026-12-12: the app catches up with the Command Center's three-group slash command list (its `7a272a8f`, `5343449f`): rewritten NV-21, NV-22, NV-10; sky-blue mark as on the web (Needs you entry hxt1); `composer.commandProject` approved by the Main Operator (Needs you entry k0qu).

2026-12-14: NC-24, the Card's texts `.privacySensitive()`, provisional until the device test (ADR 0006 amendment, Handoff #1863).

2026-12-16: the app catches up with the Command Center's Needs you page (`GET /needs_you`, merge `c734bd50`; Handoff #1923): it is the root of a new first tab "Needs you" (`tab-bar.md`, TB-18; the Main Operator's decision of 2026-12-16), and the Home Screen Action "Needs you" opens it (SB-24, TB-7) instead of the dashboard. Title `tab.needs-you` awaiting approval.

2026-12-16: the Tab Bar follows the shared companion-app pattern (the Main Operator's decision for all their companion apps): tabs read from the Command Center's `nav.main` (`tab-bar.md`, TB-19, TB-20; ADR 0010; glossary **Top Navigation**). No fixed last tab and no ☰ (Needs you entry fl1g); the web lists Needs you first, and the app opens on the first tab (j5jn). The Command Center's part goes as a Handoff.

2026-12-23: the app catches up with the Command Center's compact Needs you tab (merge `d5051488`, its `NeedsYouCard` change): a Needs you entry's detail is `/needs_you/popovers/<id>`, so every `/needs_you/…` address from outside the app opens in the Needs you tab (`AppTab.home(for:)`; TB-7, TB-18), and Back shows the list. A Command Approval Request's Card `top_path` is its detail, a managed Session's its Session Chat, a refused GitHub review's its detail, a failed Auto Deploy's `/projects/<id>`, any other entry `/needs_you`; low disk, memory pressure, reconcile and blocker pushes send `path: "/needs_you"` (they sent `/`). Rewritten: TB-18, SB-35, NC-13, `app-push.md`, the Card and push payloads, `bin/stub-server`.

2026-12-30: the connection error screen says what went wrong (SB-9: gone, server error, unreachable with or without a status) and goes away by itself once the page itself has loaded (SB-9a); `bin/stub-server` gets `/__fail/<status>`.

2026-12-30: the Tab Bar's bar title follows the web's hidden headings (`tab-bar.md`, TB-22): a tab's first page shows the tab's name, since the dashboard's `<title>` is "(3) CC"; pushed pages and sheets keep the page title. The Command Center served `nav.main` since `d06ec912` (2026-12-17), the headline hiding since `94873f41` (2026-12-18) and `data-low-quota` since `8ab60e41` (2026-12-20); `tab-bar.md`'s contract drops its "not built yet" notes.

2026-12-30: the app's spec, stub and checks catch up with the Session Chat's Needs you cards of 2026-12-14 to 29 (Command Center `4da610cc`, `568c9307` options with "Decline all", `a130c15d` a command to run, `52f84c40` an approval, `8cb25b58` a login request). Rewritten: `SB-34`, `SB-35`, `bin/stub-server` (k5, k6, k7), check 15 (`docs/simulator-checks-pushes.md`). No change to what the app does: the web view shows what the server sends. Checked on the simulator against the stub (`SB-34`, `SB-35`). A Work Item of the Orchestrator.

2027-01-01: "APNs" says what the server does without its key file and that Needs you then lists `push_key_missing` (the Command Center's merge `74b5aed08`). `docs/spec/app-push.md` lists `auto_deploy` as a fifth pushed alert (the Command Center's `b54e98cc2`, 2026-12-21). Docs only; no change to what the app does.
