Command Center iOS: native "Start" button in the ＋ Task sheet and a native menu for Worker actions (Hotwire Native bridge components)

## Goal

Two bridge components the Main Operator approved on 2026-11-08 in the Orchestrator's chat ("do all of them 1 to 8"):

1. **`form`**: in a sheet whose form has one primary button (＋ Task first), that button appears as a native button on the right of the sheet's bar ("Start"). It greys out while the form is being sent, and gives a short success haptic when the sheet closes after a successful submit. Why: a slow submit showed too little feedback, and that led to a double task.
2. **`menu`**: each Worker card's actions (End, Stop, Restart, …) open as a native iOS menu (action sheet), with End and Stop marked destructive. Why: more native and easier to hit than the web swipe drawer.

## Contract

The Rails side is Handoff #491 to the Command Center (Brief `docs/briefs/handoff-hotwire-native-alignment.md` in this repo, items 3 and 4). It builds the Stimulus `BridgeComponent`s `bridge--form` and `bridge--menu` following the **`form` and `menu` components of Hotwire Native's demo app** (`hotwire-native-ios` Demo, `@hotwired/hotwire-native-bridge`). Build the native side to the same shapes:
- component names `form` and `menu`
- the demo's events: `connect`, `submitEnabled`/`submitDisabled` for form; `display` with items `{title, index, destructive}` and a reply with the chosen index for menu
- the demo's data keys

Read the demo's Swift and JS first. If #491's Handback later reports a deviation, the Orchestrator tells you.

## How

- Register both components in `App/SceneDelegate.swift` (`Hotwire.registerBridgeComponents([...])`), code under `App/Bridge/`. Pure logic (message decoding, item mapping) goes in `Packages/CompanionKit`, test-first.
- `bin/stub-server`: add a ＋ Task sheet and a Worker card whose markup follows the demo's `bridge--form` / `bridge--menu` controllers, including the bridge JS (vendored or from a CDN in the stub only), so you can check end to end before #491 is live.
- Destructive items keep the server's `data-turbo-confirm`. Hotwire Native shows it as a native alert, so don't add a second confirmation natively.
- Spec: a new Journey file or new `SB` criteria. Glossary: add terms only if a new domain concept appears (component names are implementation, not glossary).
- **Overlap:** Worker `native-app-polish` (started alongside you) edits `App/SceneDelegate.swift` and `App/AppRouter.swift`, and `sheet-edge-cases-db25` edits `App/AppRouter.swift` and the stub. Fetch their branches before editing the same lines, and merge rather than duplicate.
- Draft pull request; mention it should be merged once #491 is deployed. No TestFlight upload.

## Done when

A draft pull request with both components, Kit tests, and simulator checks against the stub:
- ＋ Task shows "Start" in the bar, which greys out while sending, closes the sheet and plays the haptic
- a Worker card's menu shows the items with End and Stop in red, and choosing one clicks the web element, its confirmation included

Write the manual checks to start from the installed TestFlight build.
