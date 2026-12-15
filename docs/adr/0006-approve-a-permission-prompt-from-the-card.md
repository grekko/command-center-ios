# Approve a Command Approval Request or a Session's permission prompt from the Needs-you Card

Status: accepted. The Main Operator approved it on 2026-11-10 ("yes to all"), through the Orchestrator. The server half is the Command Center's ADR 0020, "Amendment of 2026-11-10" (one contract with this app); answering a permission prompt reverses the Command Center's ADR 0001 ("routes, does not relay") for one case.

The Main Operator asked for Approve buttons on the Live Activity that work as "confirm" whenever a Claude Session asks for their confirmation (Brief of 2026-11-10), the button being "essential to me in order to stay productive". Without it the Card only links to the entry: the Main Operator opens the Session's Remote Control, or a Command Request's Popover, and answers there. On 2026-11-10 they chose both scopes ("c"): a Session's tool permission prompt and a Command Request.

Decided, app side:

- **A Card Action, not a new Push Action.** A `LiveActivityIntent` button on the Lock Screen layout, the expanded Dynamic Island and, since the amendment of 2026-11-11 below, the Apple Watch's Smart Stack (`.small`). Never on the compact or minimal Dynamic Island. Still no Push Action on the Command Center's App Push for either kind.
- **Only when the Command Center says so.** The button exists only while the content state carries `top_approve: {kind, id, digest}`. The app holds no rule about which entries are approvable, so the server can narrow or widen it alone; an old server never shows the button. An unknown `kind`, or an `id` that doesn't fit its kind (a Command Approval Request's positive integer, a Session's UUID), hides the button: the id goes into the endpoint's path.
- **One endpoint per kind.** `command_request` posts to `/native/command_requests/<id>/approve`, `permission_prompt` to `/native/sessions/<id>/approve`, both with `{"digest"}`. 204 and 409 (already decided, or no longer waiting on that) are done; anything else is "Approve didn't go through".
- **What was shown is what gets approved.** The app sends back the digest unchanged. For a permission prompt it is the SHA-256 of the `top_body` the Card showed; for a Command Approval Request it is the request's own digest (of its command as filed), so the Command Center approves only what was filed and never an edit.
- **Unlock first.** `authenticationPolicy = .requiresAuthentication`, the equivalent of the Push Action's `.authenticationRequired`. The Command Center sends `top_approve` only after this is checked on the iPhone (NC-14).
- **"Yes" only.** Never "Yes, and don't ask again", never "No" or Decline: declining needs words, which belong in the Session or the Popover.

Accepted trade-offs: the Card shows at most 3 lines of `top_body`. A permission prompt's ≤ 200 characters may be cut; a Command Approval Request shows only its command's first line, then " · tap to see all", so a multi-line or long command is approved without being read in full (the Main Operator's choice, for speed). A tap on the Lock Screen is quicker than opening the Session or the Popover and so easier to give without thinking. Asking Orchestrators, Startup Prompts, plan approvals and multiple-choice questions stay out.

## Amendment of 2026-11-11: Approve on the Apple Watch too

The Main Operator, in the Orchestrator's chat on 2026-11-11: "yes want it on the watch. fix it, update adr". This reverses this ADR's first decision, which kept the button off the watch because ADR 0005 had accepted an accidental double-tap starting a Worker, and a permission prompt or a Command Request can be any shell command.

Decided:

- **The Card's `.small` layout shows Approve** under the same rule as elsewhere: only while `top_approve` decodes. The same `ApproveOnCardIntent`, so the same endpoints, digest and `.requiresAuthentication`.
- **What gets approved shows first, on the watch too.** With Approve, the watch shows `top_body` (2 lines) in place of `top_title`, then the button: the digest is of `top_body`, so the text the Main Operator sees is the text approved. Without Approve, the watch layout is unchanged (title, no body).
- **The double tap never approves.** The Main Operator on 2026-11-11: "turn it off". Why: a Card Approve can run any shell command, and a double tap (Series 9 / Ultra 2 or newer) could approve the top request unseen. That day they approved a Sysadmin Command Request (#28) from the watch two seconds before the intended test request, so the wrong request on top is a real risk even with a deliberate tap. The Approve button carries `handGestureShortcut(.primaryAction, isEnabled: false)` (iOS 18+; the app targets iOS 26) in every layout that shows it; the Card has no other primary action, so a double tap may only scroll the Smart Stack or open the Card. Apple's "Enabling double tap" page documents the modifier for widgets and Live Activities in the Smart Stack, including remote Live Activities from iOS; only `isEnabled: false` there is undocumented. The device check on TestFlight build 1.0 (116) showed it works: a double tap only cycled the Smart Stack and did not approve (NC-18 (b)).

Accepted trade-offs:

- An Approve on the wrist is quicker than one on the iPhone and so easier to give without thinking.
- The watch shows at most 2 short lines of `top_body`: a long permission prompt or command is approved after reading even less of it than on the Lock Screen (3 lines).
- Whether `.requiresAuthentication` asks for anything on the watch is not documented by Apple (its docs say only that on a locked device buttons are inactive "unless a person authenticates and unlocks their device"); NC-18 checks it.

The Command Center's ADR 0020 now carries the watch and double-tap decisions too (Command Center Proposal #604); its endpoints can't tell where a tap came from, so nothing changes on the server.

## Amendment of 2026-11-11: the why, with the entry

The Main Operator (Brief of 2026-11-11): the Card "doesn't display enough context", so they open the app to decide. The Command Center now sends `top_why` in the content state (its ADR 0020, "Why, with the entry"): a Command Request's why, or a waiting Session's title.

Decided:

- **Context only.** `top_why` shows between `top_title` and `top_body`; it is never part of `top_body`, so not of the digest: what gets approved is still `top_body` alone.
- **`top_body` and Approve win the space.** The Lock Screen gives up the why line by line before `top_body`'s third line; the order is in spec NC-20.
- **The count sits in the title row.** First the Lock Screen dropped its headline (the count) before anything else, so with a `top_why` the count almost never showed on a locked iPhone. The Main Operator chose on 2026-11-11 ("Yes, I go with your recommendation", option b) to put it at the trailing end of the `top_title` row, where it costs no height, as the expanded Dynamic Island already does: it always shows, and the title truncates first. The Card's symbol went with it at first, at full size; that made the row taller and the permission prompt lost its why line, so it was dropped, then brought back small (`.imageScale(.small)`, no taller than the title; the Main Operator on 2026-11-11: "Bring icon back at a smaller size").
- **On the watch,** with Approve, the layout stays `top_body` (2 lines) then the button, with at most 1 line of `top_why` above `top_body`, left out where it doesn't fit.

Accepted trade-off: on the watch, the why may not show at all.

## Amendment of 2026-12-14: the texts are privacy-sensitive

The Main Operator approved (Handoff #1863): `top_title`, `top_why` and `top_body` carry `.privacySensitive()`, on the Lock Screen, in the expanded Dynamic Island and in the watch layout. Where iOS redacts them on a locked iPhone, the Main Operator unlocks to read what they approve; Approve already asks for Face ID. The accepted trade-off that the Lock Screen shows what Approve approves holds only where iOS leaves the text visible (spec NC-24).

## Renamed 2026-11-20

The Command Center renamed the Command Request to Command Approval Request (its ADR 0037). Its title and decision text use the new name; dated paragraphs keep the old one. The wire kind stays `command_request`, and the endpoint stays `POST /native/command_requests/:id/approve`.
