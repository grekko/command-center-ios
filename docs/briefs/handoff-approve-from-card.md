Command Center: let the Needs-you Card's Approve answer a waiting Session's permission prompt

Why: the Main Operator asked (2026-11-10, Brief of Command Center iOS Worker add-live-activity-approve-5298) for Approve buttons on the Live Activity that "effectively work as a confirm whenever a Claude Session requests my confirmation (see Needs you)". The app side is built (Command Center iOS ADR 0006, spec NC-11…15) and shows the button only once this server work sends `top_approve`. This reverses the Command Center's ADR 0001 for one case: the Command Center answers a Pending Request itself. Needs the Main Operator's approval of that before you start; write the ADR.

## Goal

When the Needs-you Card's top entry is a Waiting Session whose Pending Request is a tool permission prompt, the Card carries `top_approve`, and one tap on Approve answers that prompt with its first option, "Yes", in the Session's herdr pane, within a second or two.

## Contract (with Command Center iOS)

- Card content state gains an optional object, sent only for that case:
  `"top_approve": {"session_id": "<Claude Code session id, lowercase UUID>", "digest": "<hex SHA-256 of the Pending Request text as the Card shows it>"}`. Everything else unchanged. Omit it for every other entry kind: Asking Orchestrators, Startup Prompts, Command Requests (ADR 0020: never from a Push Action), plan approvals, AskUserQuestion / multiple-choice questions.
- `POST /native/sessions/:session_id/approve`, JSON body `{"digest": "<hex>"}`, `Content-Type: application/json` (else 415), the Access cookie, like the other `/native/*` POSTs.
  - 204: the prompt was answered with "Yes" (option 1). Never "Yes, and don't ask again".
  - 409 `{error}`: the Session no longer waits, or waits on a different Pending Request (digest mismatch). The app counts this as done.
  - 404: unknown Session.
  - Afterwards the usual Needs you change updates the Card (next entry) or ends it.
- The app sends exactly what it got in `top_approve`; it adds no rules of its own.

## Must hold

- **Only the Main Operator's tap.** Check the Cloudflare Access JWT as ADR 0020 does for Command Requests: otherwise any Worker with the sandbox off can `curl 127.0.0.1:4060/native/sessions/<peer>/approve` and approve a peer's (or, through a peer, its own) prompt.
- **What was shown is what gets answered:** recompute the digest from the Session's current Pending Request; answer only on a match, claimed once (two taps answer once).
- **Answer the right prompt in the pane:** confirm through herdr that the pane shows that permission prompt before sending the keys; otherwise 409. How Claude Code's prompt takes "Yes" (Enter on the preselected first option, or `1`) is yours to verify.
- Log it as an Intervention answered from the Companion App.

## Context

- Needs you entries: `app/models/dashboard.rb` `needs_you` (`pending` → "waits for you", body `s.pending_request`); the Card's content state is built from the top entry.
- Typing into a pane: reconcile already does it (ADR 0006); `app/models/launcher.rb` `idle_pane`.
- Existing app endpoints: `/native/proposals/:id/approve` (handoff-approve-from-push.md).

## Done when

A draft pull request with the ADR, the content-state field, the endpoint and its tests (204, 409 on digest mismatch and on not waiting, 404, 415, rejected without a valid Access JWT, a repeated request answers once), and a Handback naming any contract change.
