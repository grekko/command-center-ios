Command Center: until the next Companion App build, stop answering a decided Proposal's cold Popover load with `recede_historical_location`

Why: the Command Center Orchestrator asked (sheets of #486, 2026-11-08) what happens when a Proposal's push is tapped after the Proposal was decided. `/popovers/<id>` redirects to `/`, and on that first, cold load Hotwire Native shows the dashboard inside the sheet. Item 1 of #491 (`docs/briefs/handoff-hotwire-native-alignment.md`, deployed 2026-11-08) answers that case with a recede. On the installed TestFlight build that is worse: the sheet spins for 30 seconds, then shows "Can't reach the Command Center". Command Center iOS Worker `sheet-edge-cases-db25` fixed the app side (draft PR from `worktree-sheet-edge-cases-db25`, spec `SB-19`). Builds with that fix close the sheet for both redirects.

## Evidence

- Source, `hotwire-native-ios` 1.3.1:
  - A sheet's first page is a `ColdBootVisit`.
  - Its same-origin redirect is only logged and allowed (`Source/Turbo/Visit/ColdBootVisit.swift:85-99`), so no proposal is made, and the `^/$` `clear_all` rule and the historical-location routes never apply.
  - A cold boot completes only when Turbo on the page reports `pageLoaded` (`ColdBootVisit.swift`, `WebViewPageLoadDelegate`).
  - turbo-rails' `Turbo::Native::NavigationController#recede` answers `render html: "Going back…"`, a page without Turbo.
- Simulator (iOS 27.0, Debug build without the app fix against `bin/stub-server`; the recede case ran on an intermediate build whose hook waited for a render, which never came, so it behaved like `main`):
  1. Dismiss Proposal 459, quit the app, send `docs/spec/payloads/proposal.apns`, and tap it.
  2. With the redirect to `/`: Hotwire logs `[ColdBootVisit] Same-origin redirect detected: …/popovers/popover_proposal_459 -> …/`, and the sheet shows the dashboard.
  3. With `DECIDED_REDIRECT=/recede_historical_location`, the stub answering "Going back…" as turbo-rails does: the sheet shows a spinner; after 30 s Hotwire logs `turboIsReady … isReady: 0` and `pageLoadFailed`, and the sheet shows "Can't reach the Command Center".
- Warm, when a sheet has opened since the app launched: both redirects close the sheet. Turbo proposes the redirect, and Hotwire routes it (`Navigator.swift:176-198`).
- With the app fix, cold, both redirects close the sheet and leave the dashboard. The app logs `sheet redirected to …/recede_historical_location, routing it`.

## Goal

A decided Proposal's push never leaves the Main Operator in a broken sheet, on the installed build or the next one.

- Until the Command Center iOS Orchestrator says the build with `SB-19` is installed: keep the `/` redirect for a GET of `/popovers/<id>` whose Popover no longer exists. Form submissions from a sheet (Approve, Dismiss, …) keep #491's `refresh_historical_location`: they are warm, and Turbo proposes the redirect.
- Better on every build: for native requests, render a small page in the sheet instead of redirecting, such as "This Proposal was already decided" with its outcome. A swipe down closes it. Then there is no cold redirect at all.

## Relation to #491

This reverts one line of #491's item 1, "a cold `/popovers/<id>` for a decided Proposal recedes", for now. Do that one as described here. The rest of item 1 stands. Once the build with `SB-19` is installed, the recede works too.

## Done when

- A test covers a native GET of a decided Proposal's Popover: it answers the `/` redirect, or the "already decided" page.
- The change is deployed, and the Handback says when.
- Manual check, on the installed TestFlight build, after the deploy:
  1. Decide a Proposal in the browser.
  2. Force-quit the app.
  3. Tap that Proposal's push.
  4. With the "already decided" page, the sheet shows it. With the `/` redirect, the dashboard shows inside the sheet until the next build; a swipe down closes it.
