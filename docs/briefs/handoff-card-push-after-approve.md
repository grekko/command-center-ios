# Handoff Brief: update the Needs-you Card within a second of a Card Approve

For: Command Center (`~/scm/grekko.command-center`). From: Command Center iOS, Worker card-stuck-after-approve-3555, 2026-11-11.

## Problem

After an Approve tap on the Needs-you Card, the Card shows "Approved" for 6–7 s before the Command Center's update brings the next entry. On build 1.0 (95) the Main Operator waited about 5 s, assumed the Card was stuck and opened the app ("the card, after approval, did not clear itself after 3s").

Evidence from `~/Library/Logs/command-center.log` (read-only). Each line pair is a Card approve, then the Card push that followed it:

| Approve (local) | Card push (UTC) | Gap |
|---|---|---|
| #18 01:47:28 | 00:47:34Z ended | 6 s |
| #19 01:57:48 | 00:57:55Z updated | 7 s |
| #20 02:02:21 | 01:02:27Z updated | 6 s |
| #21 02:02:35 | 01:02:42Z ended | 7 s |

At 02:02:26 the app asked for `GET /popovers/popover_command_request_20`. That was the Main Operator tapping the Card, and the Card still had #20 on top, so the push had not arrived yet.

## Cause

`Native::CardApprovesController`'s `after_action` runs `NeedsYouCard.catch_up`. That spawns `bin/cc-notify`, which:

- runs `sleep 3`, which exists so Claude Code can write a Session's waiting status before the Notification hook runs; it serves no purpose after an Approve;
- then boots `bin/cc notify`, which adds 2–3 s.

## What the Command Center should do

- After a Card Approve (204 or 409), send the Card's update within about 1 s.
  - For example, run `NeedsYouCard.sync` in-process, or spawn `bin/cc notify` without the sleep.
  - Keep `catch_up`'s guarantee that this never fails or slows the Approve's response beyond that.
- Keep `aps.timestamp` at the moment of sending, never earlier. The app stamps its own "Approving…" / "Approved" updates with the start of the second before the tap. Any update the Command Center sends after it took the Approve therefore outranks them, even when it lands in the same second. Command Center iOS spec NC-19 has the details.

## Done when

On the iPhone, with two Command Requests open: tap Approve on the Card, touch nothing, and the second request shows on the Card with its own Approve within about 2 s.
