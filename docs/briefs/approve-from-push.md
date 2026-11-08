Command Center iOS: Approve a Proposal from its push, first button, so a double-tap on the Apple Watch approves it

## Goal

A Proposal's App Push offers **Approve** as its first button and Dismiss as its second. On the Apple Watch (Series 9 / Ultra 2 or newer), the double-tap gesture runs the first button, so a double-tap approves. Why: the Main Operator wants to approve Proposals from the watch without taking out the iPhone. They decided on 2026-11-07 in the Orchestrator's chat, knowing that a double-tap is easy to trigger by accident and that an approval starts Workers. Their answer: "q21 want it". This reverses the earlier decision "Approve never from a push" (GLOSSARY Push Action, spec `dismiss-proposal.md`). Don't reopen it.

## What to build

- Category `PROPOSAL`: actions `[Approve, Dismiss]` in this order. Approve calls `POST /native/proposals/:id/approve` (contract below) in the background, the same way Dismiss does: JSON `{}`, Access cookie from the web view store, 409 = done, a failure posts the local "didn't go through" notice that opens the Proposal.
- Authentication: keep `.authenticationRequired` on Approve as on Dismiss, so a locked iPhone asks for Face ID. Likely (unchecked; check Apple's docs and say what you find): on the watch, a worn, unlocked watch counts as authenticated, so the double-tap still works there.
- Likely (unchecked; check Apple's docs): the double-tap runs the first action of a mirrored iPhone notification with no Watch app. If it needs more (for example a Watch app or a specific action option), say so in the Handback and build only what holds.
- New copy `push.action.approve` "Approve", and a failure notice "Approve didn't go through", both marked awaiting approval in the spec's copy table.
- Update the glossary (Push Action: Approve and Dismiss on Proposals), the spec (a new Journey `approve-proposal.md` with prefix `PA`, or extend `dismiss-proposal.md`), and write ADR 0005: Approve from a push. It reverses the earlier decision, and accidental double-taps are the accepted trade-off.

## Contract

The server side is filed as a Handoff to the Command Center (Proposal #472, Brief `docs/briefs/handoff-approve-from-push.md` in this repo). It holds the contract: `POST /native/proposals/:id/approve`, with 204, 409 meaning not open (done), 404 and 415. Proposal pushes themselves come from Handoff #460. Neither is live yet: test against `bin/stub-server` (add the approve endpoint there) and with `xcrun simctl push`.

## Context

- Read `AGENTS.md`, `GLOSSARY.md`, `docs/adr/`, `docs/spec/` (above all `dismiss-proposal.md`). The Dismiss action is the pattern to copy.
- This repo works with draft pull requests now (past the first TestFlight build).
- TestFlight: don't upload. Auto mode refuses `bin/testflight` for Workers. When the PR is ready, hand back; the Orchestrator uploads.

## Done when

A draft pull request with the Approve action, the stub endpoint, spec, glossary and ADR 0005, `swift test` green, both targets build, and the action checked on the simulator against the stub (a banner shows Approve first; Approve after a force-quit posts `{}` and gets 204; 409 shows no notice; a failure shows the notice). Write manual checks to start from the installed TestFlight build on the iPhone and the watch, never from checkout or setup.
