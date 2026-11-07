Command Center: send a quiet App Push for each new Proposal, with the Dismiss button

Why: the Main Operator wants to dismiss Proposals straight from the iPhone. The Companion App already has the Dismiss button and the server has the endpoint (#459), but no push carries a Proposal today, because Proposals are not Needs you entries. The Main Operator decided on 2026-11-07, in the Command Center iOS Orchestrator's chat (question: "each new Proposal sends one quiet App Push (no sound) with Dismiss, but doesn't count toward the Needs-you Card"; their answer: "yes").

## Goal

Each new Proposal (any kind: Improvement, Lesson, Handoff) sends one App Push to the Companion App:
- `interruption-level: passive`, no sound
- `aps.category` `PROPOSAL`, custom `proposal_id`
- title "<Project> · Proposal", body the Proposal's title (≤ 200 chars)
- `thread-id` the Project slug, `apns-collapse-id` `proposal:<id>`
- `path` to the Proposal's page if one exists, else "/"

It is **not** a Needs you entry: it doesn't count toward the Needs-you Card, and Pushover gets nothing new.

## Context

- Built on #459 (branch `worktree-command-center-send-app-pushes-67ca`, or `main` once merged): `app/models/app_push.rb`, `app/models/apns.rb`, `POST /native/proposals/:id/dismiss`. Likely #459 is not merged yet when you start: check `bin/cc status` and its Handback (`bin/cc report command-center-send-app-pushes-67ca`) first; build on its branch if it's still open.
- The iOS side is done: `~/scm/command-center-ios` `docs/spec/dismiss-proposal.md` (DP-1…7) and the glossary term App Push.
- Keep the dedup and retry rules of `push.rb` / `app_push.rb`: one push per Proposal, never a second one for the same id.

## Done when

A draft pull request with the push, tests for its payload and that it is sent once per Proposal and never counted in the Card, and a Handback that says whether the payload differs from the above.
