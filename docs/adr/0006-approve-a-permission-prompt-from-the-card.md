# Approve a Command Request or a Session's permission prompt from the Needs-you Card

Status: accepted. The Main Operator approved it on 2026-11-10 ("yes to all"), through the Orchestrator. The server half is the Command Center's ADR 0020, "Amendment of 2026-11-10" (one contract with this app); answering a permission prompt reverses the Command Center's ADR 0001 ("routes, does not relay") for one case.

The Main Operator asked for Approve buttons on the Live Activity that work as "confirm" whenever a Claude Session asks for their confirmation (Brief of 2026-11-10), the button being "essential to me in order to stay productive". Without it the Card only links to the entry: the Main Operator opens the Session's Remote Control, or a Command Request's Popover, and answers there. On 2026-11-10 they chose both scopes ("c"): a Session's tool permission prompt and a Command Request.

Decided, app side:

- **A Card Action, not a new Push Action.** A `LiveActivityIntent` button on the Lock Screen layout, the expanded Dynamic Island and, since the amendment of 2026-11-11 below, the Apple Watch's Smart Stack (`.small`). Never on the compact or minimal Dynamic Island. Still no Push Action on the Command Center's App Push for either kind.
- **Only when the Command Center says so.** The button exists only while the content state carries `top_approve: {kind, id, digest}`. The app holds no rule about which entries are approvable, so the server can narrow or widen it alone; an old server never shows the button. An unknown `kind`, or an `id` that doesn't fit its kind (a Command Request's positive integer, a Session's UUID), hides the button: the id goes into the endpoint's path.
- **One endpoint per kind.** `command_request` posts to `/native/command_requests/<id>/approve`, `permission_prompt` to `/native/sessions/<id>/approve`, both with `{"digest"}`. 204 and 409 (already decided, or no longer waiting on that) are done; anything else is "Approve didn't go through".
- **What was shown is what gets approved.** The app sends back the digest unchanged. For a permission prompt it is the SHA-256 of the `top_body` the Card showed; for a Command Request it is the request's own digest (of its command as filed), so the Command Center approves only what was filed and never an edit.
- **Unlock first.** `authenticationPolicy = .requiresAuthentication`, the equivalent of the Push Action's `.authenticationRequired`. The Command Center sends `top_approve` only after this is checked on the iPhone (NC-14).
- **"Yes" only.** Never "Yes, and don't ask again", never "No" or Decline: declining needs words, which belong in the Session or the Popover.

Accepted trade-offs: the Card shows at most 3 lines of `top_body`. A permission prompt's ≤ 200 characters may be cut; a Command Request shows only its command's first line, then " · tap to see all", so a multi-line or long command is approved without being read in full (the Main Operator's choice, for speed). A tap on the Lock Screen is quicker than opening the Session or the Popover and so easier to give without thinking. Asking Orchestrators, Startup Prompts, plan approvals and multiple-choice questions stay out.

## Amendment of 2026-11-11: Approve on the Apple Watch too

The Main Operator, in the Orchestrator's chat on 2026-11-11: "yes want it on the watch. fix it, update adr". This reverses this ADR's first decision, which kept the button off the watch because ADR 0005 had accepted an accidental double-tap starting a Worker, and a permission prompt or a Command Request can be any shell command.

Decided:

- **The Card's `.small` layout shows Approve** under the same rule as elsewhere: only while `top_approve` decodes. The same `ApproveOnCardIntent`, so the same endpoints, digest and `.requiresAuthentication`.
- **What gets approved shows first, on the watch too.** With Approve, the watch shows `top_body` (2 lines) in place of `top_title`, then the button: the digest is of `top_body`, so the text the Main Operator sees is the text approved. Without Approve, the watch layout is unchanged (title, no body).
- **No guard against the double-tap.** If watchOS runs the Card's button on a double-tap, so be it; `handGestureShortcut(.primaryAction, isEnabled: false)` (iOS 18+) is a candidate to stop it, untested, and left out on purpose. NC-18 finds out what the watch does.

Accepted trade-offs:

- An Approve on the wrist is quicker than one on the iPhone and so easier to give without thinking; a double-tap (if it reaches the button) is easier still, and can approve any shell command almost unseen.
- The watch shows at most 2 short lines of `top_body`: a long permission prompt or command is approved after reading even less of it than on the Lock Screen (3 lines).
- Whether `.requiresAuthentication` asks for anything on the watch is not documented by Apple (its docs say only that on a locked device buttons are inactive "unless a person authenticates and unlocks their device"); NC-18 checks it.

The Command Center's ADR 0020 says the Card's button is "not the Apple Watch's double-tap, which stays without it". That text needs the same amendment there (Handoff); its endpoints can't tell where a tap came from, so nothing changes on the server.
