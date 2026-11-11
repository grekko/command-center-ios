# Handoff Brief: ADR 0020 says a watch double tap may approve; it no longer may

For: Command Center (`~/scm/grekko.command-center`). From: Command Center iOS, Worker card-no-double-tap-f43e, 2026-11-11.

The Main Operator decided on 2026-11-11: "turn it off". A Card Approve can run any shell command, and a double tap could approve the top request unseen; that day they approved Sysadmin Command Request #28 from the watch two seconds before the intended test request. The app's Approve button now carries `handGestureShortcut(.primaryAction, isEnabled: false)` (Command Center iOS ADR 0006, spec NC-18 (b)). Nothing changes on the server: its endpoints can't tell where a tap came from.

Change in `docs/adr/0020-command-requests-approved-from-the-phone.md`:

1. The "**The Apple Watch shows it too**" bullet: replace "A watch double-tap may trigger it: accepted, not guarded; NC-18 finds out what the watch does." with "A watch double tap never triggers it: the button opts out of the double tap (`handGestureShortcut(.primaryAction, isEnabled: false)`; the Main Operator, 2026-11-11: \"turn it off\"); NC-18 (b) checks it on the watch."
2. The "Accepted trade-offs of the Card's Approve" paragraph: drop "a double-tap (if it reaches the button) is easier still, and can run any shell command almost unseen." (keep "On the wrist it is quicker than on the iPhone and so easier to give without thinking").
3. Line 17's sentence "the Card's Approve (below) is the only button that acts from the Lock Screen or the watch" stays true; no change.

Done when ADR 0020 matches Command Center iOS ADR 0006's "The double tap never approves" bullet.
