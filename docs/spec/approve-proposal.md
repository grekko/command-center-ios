# Journey: Approve a Proposal from its App Push

Persona: the Main Operator. Screens: the expanded App Push of a Proposal on the Lock Screen or in Notification Centre, and the same push mirrored to the paired Apple Watch. Decision: ADR 0005.

A Proposal's App Push (`aps.category` `PROPOSAL`, `proposal_id`) offers two Push Actions, **Approve** first and Dismiss second (`dismiss-proposal.md`). Approve first so the Apple Watch's double-tap, which runs a notification's primary action, approves. Server side: `docs/briefs/handoff-approve-from-push.md` (Proposal #472).

## Acceptance criteria

- **PA-1** Given an App Push with category `PROPOSAL`, when the Main Operator long-presses or expands it, then it shows "Approve" as the first button (default style) and "Dismiss" as the second.
- **PA-2** Given the iPhone is locked, when they tap Approve, then iOS asks for Face ID / passcode first (`.authenticationRequired`).
- **PA-3** Given they tapped Approve, then the app (launched in the background if needed, not brought to the front) sends `POST /native/proposals/<proposal_id>/approve` with the Access cookie from the web view's cookie store (`SB-6`), `Content-Type: application/json` and body `{}`, and on a 204, or a 409 (the Proposal is no longer open), the push disappears and nothing else shows.
- **PA-4** Given the request fails (network, any other status, "needs login" as in `SB-8`, or a missing `proposal_id`), then the app posts a local notification "Approve didn't go through" with "<push body>. Open to approve it in the app.", whose tap opens the push's `path` (or the dashboard).
- **PA-5** Given the request runs, then the app finishes it within the time iOS gives a notification action in the background (a background task around it; timeout 20 s).
- **PA-6** Manual check, iPhone: with the TestFlight build installed and signed in, force-quit CC, lock the iPhone, wait for a Proposal's App Push, expand it and tap Approve; after Face ID, the Proposal shows as approved on the dashboard and its Worker starts.
- **PA-7** Manual check, Apple Watch: with the TestFlight build installed on the iPhone and signed in, the watch (Series 9 / Ultra 2 or newer) paired, worn and unlocked, and the iPhone locked in a pocket (CC has no Watch app): when a Proposal's App Push arrives on the watch, raise the wrist and double-tap (twice if the first one only scrolls the push); the Proposal shows as approved on the dashboard. If the watch asks to unlock the iPhone instead, or the double-tap runs Dismiss or nothing, note what it did: ADR 0005 assumes it approves. If nothing arrives on the watch, check that Watch app › Notifications › CC mirrors the iPhone.

PA-6 and PA-7 need the Command Center's Proposal pushes (Handoff #460) and approve endpoint (#472) live.

## Kit tests

Building the approve request (path, method, JSON headers, body `{}`) and classifying its response: 409 is done, everything else as `SB-8`.
