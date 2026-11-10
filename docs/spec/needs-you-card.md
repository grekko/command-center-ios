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
- **NC-9** Given a running Card and an Apple Watch paired with the iPhone, then the Card appears in the watch's Smart Stack (iOS does this itself, no Watch app) in its own `.small` layout: headline "3 need you" ("1 needs you", the same `card.count`) and below it `top_title` (up to 2 lines, truncated); no `top_body`. The Lock Screen is unchanged (`NC-4`).
- **NC-10** Given the Card in the watch's Smart Stack, when the Main Operator taps it, then watchOS shows the Card with the option to open the app on the iPhone (the system's behaviour, per Apple's "Launching your app from a Live Activity"); opening it there behaves as `NC-6`.

## Card Action: Approve (ADR 0006)

Server side: `docs/briefs/handoff-approve-from-card.md`. Until the Command Center sends `top_approve`, the Card looks and works as above.

- **NC-11** Given the content state carries `"top_approve": {"session_id": "<Claude Code session id>", "digest": "<hex SHA-256 of top_body>"}`, then the Lock Screen layout and the expanded Dynamic Island show a full-width "Approve" button below the entry; without it, or with it malformed, no button and the rest of the Card unchanged. Never on the Apple Watch's `.small` layout, the compact or the minimal Dynamic Island.
- **NC-12** Given the button shows, when the Main Operator taps it, then iOS runs `ApproveOnCardIntent` (a `LiveActivityIntent`) in the app's process without bringing it forward, and the app sends `POST /native/sessions/<session_id>/approve` with body `{"digest": "<digest>"}`, JSON headers and the Access cookie (`SB-6`), with a background task and a 20 s timeout. A `session_id` that isn't a UUID sends nothing and counts as a failure. 204 or 409 (the Session no longer waits on that prompt) is done: the Command Center updates or ends the Card itself.
- **NC-13** Given the request fails (network, needs login as in `SB-8`, any other status), then the app posts the notice "Approve didn't go through" / "<top_body>. Open to approve it in the app.", whose tap opens `top_path` (as `PA-4`).
- **NC-14** Given the iPhone is locked, when the Main Operator taps Approve, then iOS asks for Face ID / the passcode first (`authenticationPolicy = .requiresAuthentication`, as `PA-2`). Manual check on the iPhone: the simulator has no passcode.
- **NC-15** Manual check, iPhone, once the Command Center sends `top_approve`: force-quit CC, lock the iPhone while a Worker waits on a Bash permission prompt; the Card shows the prompt and Approve; tap it, unlock; the Worker continues as if "Yes" (option 1) had been picked in its pane, and the Card moves to the next entry or ends.

## Checks without #459

A Debug build starts a Card locally (`Activity.request` with `pushType: .token`) from a debug launch argument, so the layout and `NC-3` are checked on the simulator; updates are sent with `xcrun simctl push` using a `liveactivity` payload from `docs/spec/payloads/`. Add `-cardApprove YES` to start it with `top_approve` (NC-11); `bin/stub-server` answers the approve with 204, a repeat with 409.
