Command Center: drop ＋ Task's draft after a successful Start from the Companion App's sheet

Why: the Command Center Orchestrator asked (sheets of #486, 2026-11-08) whether the Brief's draft comes back the next time ＋ Task opens after a successful Start from the sheet. It does. Command Center iOS Worker `sheet-edge-cases-db25` confirmed it on the simulator. Every Start in the app leaves its Brief behind, and the next ＋ Task for that Project opens pre-filled with a Brief already sent.

## Evidence

- `keep_draft_controller.js` drops a draft only in `restore()`, using `this.sent`, which `submitted()` set on the same controller instance. `restore()` runs on `connect` and on `turbo:render`. The controller sits on `<body>` (`layouts/application.html.erb:24`).
- Browser: Start redirects `/` to `/`. That is a morph, so the body and its controller survive, and `restore()` drops the draft.
- App: the sheet's web view never renders after the submit. Turbo hands the redirect to Hotwire Native as a proposal, and Hotwire closes the sheet and reloads the dashboard in the main web view.
- The main web view's controller never saw the submit (`sent` is null there). The sheet's controller is gone the next time a page replaces the sheet's body.
- Both web views share `localStorage`, so the draft stays and `connect` restores it into the next ＋ Task.
- Simulator (iOS 27.0, Debug build against `bin/stub-server`, whose inline copy of keep-draft keeps `sent` on `<body>` as the controller does):
  1. Open ＋ Task, type "draft one", tap Start.
  2. The sheet closes and the dashboard shows "Started Worker for: draft one".
  3. Open ＋ Task again: the Brief field shows "draft one".

## Goal

After a successful Start in the app, the next ＋ Task opens empty. After a failed Start (the redirect's page shows `[role=alert]`), it keeps the draft, as now. Browsers behave as now.

One way: `submitted()` also writes the sent keys to `localStorage` (e.g. `keep-draft:sent`). Then `restore()`, when `this.sent` is null, takes the keys from there. The next render in any web view settles them: the dashboard reloaded behind the sheet, with or without an alert. Clear `keep-draft:sent` once it is used. Keep the "never lose a draft after a full reload" property: an unsettled `keep-draft:sent` must not drop a draft before a render without an alert.

## Relation to #491

Item 1 of #491 (`docs/briefs/handoff-hotwire-native-alignment.md`, deployed 2026-11-08) makes ＋ Task answer native requests with a redirect to `/refresh_historical_location`. That doesn't fix this. Checked on the simulator with the stub answering that way: the stub logged `POST /projects/1/tasks` 303, then `GET /refresh_historical_location`, then `GET /`. The dashboard showed "Started Worker for: draft one two", and the next ＋ Task again held "draft one two". The reason: the sheet still closes without rendering, and the refresh renders in the main web view, whose controller never saw the submit. Both are needed. The approach above works with either redirect, since the main web view renders the dashboard in both.

## Done when

- A system or JS test covers it: a successful submit whose redirect renders in a different document drops the draft, and a failed one keeps it.
- The change is deployed, and the Handback says when.
- Manual check, on the installed TestFlight build, after the deploy:
  1. On a Project card tap ＋ Task, type a Brief, tap Start.
  2. Tap ＋ Task again: the Brief is empty.
  3. Repeat with a Start that fails (e.g. the Project's Worker limit reached): the alert shows on the card, and ＋ Task still holds the Brief.
