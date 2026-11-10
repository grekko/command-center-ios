# Journey: Needs-you Card on the Lock Screen and the Apple Watch

Persona: the Main Operator. Screens: the Lock Screen, the Dynamic Island and the paired Apple Watch's Smart Stack.

The Needs-you Card is a Live Activity the Command Center starts, updates and ends by push (#459): started by push-to-start when Needs you goes from empty to non-empty, updated on each change, ended when empty, restarted if iOS ended it. The app's part: offer the tokens and draw the Card.

## Contract (#459)

- Attributes type `NeedsYouAttributes` (exactly this Swift type name), no static fields.
- Content state JSON `{"count": 3, "top_title": "Command Center iOS · asks you", "top_body": "≤ ~200 characters", "top_path": "/projects/12"}`.
- Topic `de.grekko.cc-ios.push-type.liveactivity`, `apns-push-type: liveactivity`.

## Acceptance criteria

- **NC-1** Given the content state JSON of the contract, then `NeedsYouAttributes.ContentState` decodes it exactly: `top_title`, `top_body`, `top_path` map through explicit `CodingKeys` (Swift's default keys would not match). A Kit test decodes the contract JSON verbatim.
- **NC-2** Given the app has launched with notifications allowed, then it reads `Activity<NeedsYouAttributes>.pushToStartTokenUpdates` and, whenever a token arrives or changes, posts `POST /native/devices` again with the APNs token plus `push_to_start_token`. Device registration never waits for it (`SB-7`).
- **NC-3** Given a Card was started (by push or otherwise), then the app observes `Activity<NeedsYouAttributes>.activityUpdates` and each activity's `pushTokenUpdates`, and posts `POST /native/live_activities {activity_id, push_token}` for every new token, also when iOS woke the app in the background for it.
- **NC-4** Given a running Card, then the Lock Screen shows: headline "3 need you" ("1 needs you"), below it `top_title` and `top_body` (body up to 3 lines, truncated), in the system's Live Activity style with the app's tint, legible in light and dark.
- **NC-5** Given a running Card on an iPhone with a Dynamic Island, then compact leading shows the app symbol, compact trailing and minimal show the count, expanded shows the Lock Screen content.
- **NC-6** Given a running Card, when the Main Operator taps it, then the app opens `top_path` (validated as in `AP-3`; invalid or empty opens the dashboard).
- **NC-7** Given the server ends the Card (count 0), then it disappears; the app does nothing itself.
- **NC-8** Given the Info.plist, then `NSSupportsLiveActivities` is `YES` and `NSSupportsLiveActivitiesFrequentUpdates` is `YES` (Needs you can change often).
- **NC-9** Given a running Card and an Apple Watch paired with the iPhone, then the Card appears in the watch's Smart Stack (iOS does this itself, no Watch app) in its own `.small` layout: headline "3 need you" ("1 needs you", the same `card.count`) and below it `top_title` (up to 2 lines, truncated); no `top_body`. With `top_approve` (NC-11), a smaller headline, then `top_body` (up to 2 lines) in place of `top_title`, then Approve. The Lock Screen is unchanged (`NC-4`).
- **NC-10** Given the Card in the watch's Smart Stack, when the Main Operator taps it, then watchOS shows the Card with the option to open the app on the iPhone (the system's behaviour, per Apple's "Launching your app from a Live Activity"); opening it there behaves as `NC-6`.
- **NC-17** Given the app posts `POST /native/devices` (each launch, `SB-7`), then the body carries `live_activity_ids`: the ids of the Cards in `Activity<NeedsYouAttributes>.activities` whose `activityState` is `.active` or `.stale` (`[]` when none). The Command Center then drops a Card it still holds whose `activity_id` isn't in that list (iOS ended it or the Main Operator swiped it away, and APNs went on answering 200 to its update token), so its next change starts a new one by push-to-start (2026-11-10: the Card stayed away for hours after build 85 was installed).

## Card Action: Approve (ADR 0006)

Server side: the Command Center's ADR 0020, "Amendment of 2026-11-10". Until the Command Center sends `top_approve`, the Card looks and works as above.

- **NC-11** Given the content state carries `"top_approve": {"kind": "command_request" | "permission_prompt", "id": …, "digest": "<hex>"}`, with `id` a positive integer (JSON number or string) for `command_request` and a Session's UUID for `permission_prompt`, then the Lock Screen layout and the expanded Dynamic Island show a full-width "Approve" button below the entry, so `top_body` (a Command Request's command, a Session's permission prompt) shows first; without `top_approve`, or with an unknown `kind`, an `id` that doesn't fit its kind or a field missing, no button and the rest of the Card unchanged. The Apple Watch's `.small` layout shows it too (NC-9, ADR 0006 amendment of 2026-11-11), as a small full-width button; never the compact or the minimal Dynamic Island.
- **NC-12** Given the button shows, when the Main Operator taps it, then iOS runs `ApproveOnCardIntent` (a `LiveActivityIntent`) in the app's process without bringing it forward, and the app sends `POST /native/command_requests/<id>/approve` (`command_request`) or `POST /native/sessions/<id>/approve` (`permission_prompt`, the UUID in lowercase) with body `{"digest": "<digest>"}` unchanged, JSON headers and the Access cookie (`SB-6`), with a background task and a 20 s timeout. 204, or 409 (already decided, or the Session no longer waits on that prompt), is done: the Command Center updates or ends the Card itself.
- **NC-13** Given the request fails (network, needs login as in `SB-8`, 403, 404, 415, 422, any other status), then the app posts the notice "Approve didn't go through" / "<top_body>. Open to approve it in the app.", whose tap opens `top_path` (as `PA-4`).
- **NC-14** Given the iPhone is locked, when the Main Operator taps Approve, then iOS asks for Face ID / the passcode first (`authenticationPolicy = .requiresAuthentication`, as `PA-2`). Manual check on the iPhone: the simulator has no passcode.
- **NC-15** Manual check, iPhone, once the Command Center sends `top_approve`: force-quit CC, lock the iPhone while a Worker waits on a Bash permission prompt; the Card shows the prompt and Approve; tap it, unlock; the Worker continues as if "Yes" (option 1) had been picked in its pane, and the Card moves to the next entry or ends.
- **NC-16** Manual check, iPhone, as NC-15 but with a Worker's open Command Request on top: the Card shows its command's first line and Approve; tap it, unlock; the Command Center types the command into the Worker's pane as `! <command>`, and the Card moves to the next entry or ends.
- **NC-18** Manual check, Apple Watch (TestFlight build on the iPhone, watch paired, worn and unlocked), with a harmless Command Request on top (a Worker asked to file `echo hi`): (a) iPhone locked in a pocket: raise the wrist, open the Smart Stack; the Card shows "… need you", `echo hi` and Approve; tap Approve; note whether the watch or the iPhone asks to unlock, and whether the Command Center types `! echo hi` into the Worker's pane. (b) With the next harmless request on top and the Card focused in the Smart Stack, double-tap (Series 9 / Ultra 2 or newer); note whether it approves, scrolls, or opens the Card. (c) Repeat (a) with the iPhone unlocked. `! echo hi` in the pane shows the iPhone app sent it: the watch holds no Access cookie. ADR 0006's amendment accepts whatever (b) shows; if (a) can't approve without the iPhone, say so.

## Checks without #459

A Debug build starts a Card locally (`Activity.request` with `pushType: .token`) from a debug launch argument, so the layout and `NC-3` are checked on the simulator. `xcrun simctl push` can't update a running Live Activity (that needs APNs, AGENTS.md step 6): to see another content state, relaunch with a different debug argument. Add `-cardApprove YES` to start it with a permission prompt's `top_approve`, `-cardApprove command` with a Command Request's (NC-11); `card-approve.apns` and `card-approve-command-request.apns` hold the same two content states as the Command Center sends them. `bin/stub-server` answers either approve with 204, a repeat with 409.
