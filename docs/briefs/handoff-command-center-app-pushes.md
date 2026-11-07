Command Center: send App Pushes and the Needs-you Card to the Main Operator's new iPhone app, then retire Pushover for Command Center pushes

Why: Pushover pushes are too many, open no useful context, carry no detail and mix with the Main Operator's other alerts. The Main Operator agreed a native Companion App (repo `grekko/command-center-ios`, Project "Command Center iOS") on 2026-11-07; it needs this server side. The iOS app is built in parallel by that Project's Workers against the contract below.

## Goal

The Command Center sends each Needs you entry as an APNs push to the Companion App, with detail and a link to the right page, keeps a Live Activity ("Needs-you Card") current, accepts device registration from the app, and switches Pushover off for Command Center pushes after a 7-day overlap.

## Agreed with the Main Operator (do not reopen)

Read `~/scm/command-center-ios/GLOSSARY.md` and `docs/adr/` there (Companion App, App Push, Needs-you Card, Push Action).
- Only Needs you entries push (as today, `Dashboard#needs_you`). One App Push per entry; a change to the same entry replaces it (`apns-collapse-id`), never adds one. One push per waiting Session, not one per new wait.
- Grouped by Project (`thread-id`).
- Up to ~200 characters of content per push: the question, Handback summary or Proposal title. This deliberately reverses "only names leave the Mac" for App Pushes (iOS ADR 0003). Pushover keeps sending names only.
- Push Action: Dismiss on Proposals only. Approve never from a push.
- One Needs-you Card: count of open entries plus the top one. Started by push-to-start when Needs you goes from empty to non-empty, updated on each change, ended when empty, restarted if iOS ended it (8 h limit) while entries remain.
- Auth: the app logs in through Cloudflare Access in its web view and reuses that cookie for native requests. No service token, no Bypass path (iOS ADR 0002). Set the Access session duration of the cc.grekko.de application to 30 days (`access` skill, Cloudflare).
- Pushover: runs in parallel for 7 days from the first App Push the app received, then stops for Command Center pushes automatically, but only if a device was registered and App Pushes were delivered in that time; otherwise Pushover stays on.
- Write an ADR in this repo that supersedes ADR 0014's rejection of a native app; link to the iOS repo's ADR 0001.

## Contract with the iOS app (proposed by the iOS Orchestrator; change it only together with that Project, via `bin/cc report` / a note to its Orchestrator)

- `POST /native/devices` with JSON `{apns_token, environment: "sandbox"|"production", push_to_start_token?}`: upsert per token. Authenticated by the Access cookie.
- `POST /native/live_activities` with JSON `{activity_id, push_token}`: the update token of a running Needs-you Card.
- `POST /native/proposals/:id/dismiss`: Dismiss from the Push Action, same effect as the dashboard's Dismiss; JSON, no CSRF form token (the app sends no page). Likely: skip CSRF only on `/native/*`; check whether verifying `Cf-Access-Jwt-Assertion` is warranted.
- `GET /native/path_configuration/ios.json`: Hotwire Native path configuration (the iOS Worker supplies the rules).
- Alert payload: `aps.alert.title` "<Project> · <kind>", `aps.alert.body` ≤ ~200 chars, `aps.thread-id` Project slug, `aps.category` `PROPOSAL` for Proposals (else none), header `apns-collapse-id` from the entry key (≤ 64 bytes; hash if longer), custom `path` (relative Command Center path to open) or `url` (absolute link, e.g. the Session's claude.ai Remote Control link for "waits for you"), `proposal_id` for Proposals.
- Live Activity: `apns-push-type: liveactivity`, topic `de.grekko.cc-ios.push-type.liveactivity`, attributes type `NeedsYouAttributes` (no static fields), content state `{count, top_title, top_body, top_path}`.
- APNs topic `de.grekko.cc-ios`, team `G42DG8HWAK`. TestFlight builds register `production`, Xcode builds `sandbox`.

## Context

- Pushes today: `app/models/push.rb` (Pushover, dedup by entry key, retry rules), ADR 0014, `bin/cc-notify` hook, `Dashboard#needs_you` (`app/models/dashboard.rb`). Keep its dedup and retry behaviour for APNs.
- APNs key (gate): the Main Operator saves it as `~/.apns/AuthKey_<KEYID>.p8` (task in `~/scm/command-center-ios/todo.md`). Likely not there yet when you start: build and test against a fake sender first; check the file exists before any live send, and if missing, ask the Main Operator and hold. Never print the key.
- Production only sends, as Pushover does today. HTTP/2 to APNs: pick a maintained gem or a small client; say which and why in the PR.

## Done when

A draft pull request in this repo with the endpoints, APNs sender (alerts and Live Activity), Pushover cutover, ADR and GLOSSARY terms, tests for payload building, collapse, Card start/update/end and cutover rules; the Access session set to 30 days; and the Handback names what the iOS Project must know (final contract, anything changed).
