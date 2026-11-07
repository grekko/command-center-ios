Command Center: let the iPhone/Apple Watch app approve a Proposal straight from its push

Why: the Main Operator wants to approve Proposals from the Apple Watch with a double-tap. The watch runs a notification's first button on a double-tap, so the Proposal push gets "Approve" as its first button and the app needs a server endpoint to call. The Main Operator decided this on 2026-11-07 in the Command Center iOS Orchestrator's chat. They were told a double-tap is easy to trigger by accident and that an approval starts Workers; their answer: "q21 want it". This reverses their earlier "Approve never from a push".

## Goal

`POST /native/proposals/:id/approve` does what Approve on the dashboard does, with the same defaults, and answers in under a second. The Proposal push (Handoff #460) carries a category that offers Approve.

## Contract (with Command Center iOS)

- `POST /native/proposals/:id/approve`: JSON body `{}` and `Content-Type: application/json` (otherwise 415), the Access cookie, as for `/native/proposals/:id/dismiss` (#459).
  - 204: approved and its Worker started or queued.
  - 409 `{error}`: the Proposal is no longer open. The app counts that as done.
  - 404: unknown id.
  - Likely: start the Worker after responding (job or thread), as #463 asks for task submission. A double-tap on the watch must not wait 10 s.
- Defaults are the dashboard's: `Proposal#approve!` without `target`; for a Lesson with options, the recommended (first) option. Log the approval as coming from the Companion App's push, so the dashboard shows how it was approved.
- The Proposal push (from #460) sends `aps.category` `PROPOSAL` as before. The app adds Approve as the first action of that category. Nothing else in the payload changes.

## Context

- Builds on #459 (`app/controllers/native/*`, `Proposal#dismiss!` endpoint) and #460 (Proposal pushes). Likely neither is merged when you start: check `bin/cc status` and build on their branches, or wait for them.
- Existing approve: `config/routes.rb:19`, `ProposalsController#approve` (`proposal.approve!(target:, option:, ...)`).
- iOS side: `~/scm/command-center-ios`, built in parallel by that Project against this contract. Change it only together with that Project's Orchestrator.

## Done when

A draft pull request with the endpoint, its tests (204, 409, 404, 415; a Lesson gets its first option; nothing runs twice on a repeated request), and a Handback naming any contract change.
