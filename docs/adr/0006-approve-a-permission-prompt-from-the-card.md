# Approve a Session's permission prompt from the Needs-you Card

Status: proposed, waiting for the Main Operator's approval. Its server half reverses the Command Center's ADR 0001 ("routes, does not relay") for one case.

The Main Operator asked for Approve buttons on the Live Activity that work as "confirm" whenever a Claude Session asks for their confirmation (Brief of 2026-11-10). Today the Card only links to the entry, and the Command Center never answers a Pending Request itself (its ADR 0001): the Main Operator opens the Session's Remote Control and answers there.

Decided, app side:

- **A Card Action, not a new Push Action.** A `LiveActivityIntent` button on the Lock Screen layout and the expanded Dynamic Island. Not on the Apple Watch's Smart Stack: ADR 0005 accepted an accidental double-tap starting a Worker; a permission prompt can be any shell command.
- **Only when the Command Center says so.** The button exists only while the content state carries `top_approve` (Session id plus the digest of the shown Pending Request). The app holds no rule about which entries are approvable, so the server can narrow or widen it alone; an old server never shows the button.
- **What was shown is what gets approved.** The request carries the digest; the digest is of the `top_body` the Card showed, and the Command Center answers only if the Session still waits on that Pending Request, else 409 (as Command Requests do, its ADR 0020). A 409 means only that; an answer it could not deliver is an error the app reports.
- **Unlock first.** `authenticationPolicy = .requiresAuthentication`, the equivalent of the Push Action's `.authenticationRequired`. The Command Center sends `top_approve` only after this is checked on the iPhone (NC-14).
- **"Yes" only.** Never "Yes, and don't ask again", never "No": declining needs words, which belong in the Session.

Accepted trade-offs: the Card shows at most 3 lines of a ≤ 200-character Pending Request, so a long command is approved partly unread; a tap on the Lock Screen is quicker than opening the Session and so easier to give without thinking. Command Requests stay out (Command Center ADR 0020: never from a Push Action), as do Asking Orchestrators, plan approvals and multiple-choice questions.
