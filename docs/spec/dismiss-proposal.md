# Journey: Dismiss a Proposal from its App Push

Persona: the Main Operator. Screens: the expanded App Push of a Proposal on the Lock Screen or in Notification Centre.

A Proposal's App Push (`aps.category` `PROPOSAL`, `proposal_id`) has two Push Actions: Approve first (`approve-proposal.md`) and Dismiss second. Both act without opening the app.

## Acceptance criteria

- **DP-1** Given an App Push with category `PROPOSAL`, when the Main Operator long-presses or expands it, then it shows the button "Dismiss" (destructive style) second, after "Approve" (`PA-1`). Pushes without that category show no actions.
- **DP-2** Given the iPhone is locked, when they tap Dismiss, then iOS asks for Face ID / passcode first (`.authenticationRequired`).
- **DP-3** Given they tapped Dismiss, then the app (launched in the background if needed, not brought to the front) sends `POST /native/proposals/<proposal_id>/dismiss` with the Access cookie taken from the web view's cookie store (`SB-6`; no page loads in a background launch), with `Content-Type: application/json` and body `{}`, and on a 2xx (204), or a 409 (the Proposal is no longer open), the push disappears and nothing else shows.
- **DP-4** Given the request fails (network, non-2xx, "needs login" as in `SB-8`, or a missing `proposal_id`), then the app posts a local notification "Dismiss didn't go through" with "<push body>. Open to dismiss it in the app.", whose tap opens the push's `path` (or the dashboard).
- **DP-5** Given the request runs, then the app finishes it within the time iOS gives a notification action in the background (a background task around it; timeout 20 s).
- **DP-6** Given they tap the Proposal's push itself (not the button), then it opens like any App Push (`AP-1`).
- **DP-7** Manual check: force-quit the app, lock the iPhone, tap Dismiss on a Proposal's App Push; the Proposal is dismissed on the dashboard (proves `DP-3` on a cold background launch).

## Kit tests

Building the dismiss request from `userInfo` (path, method, JSON headers, no body needed) and classifying its response (`SB-8`).
