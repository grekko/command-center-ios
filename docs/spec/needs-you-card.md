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

## Checks without #459

A Debug build starts a Card locally (`Activity.request` with `pushType: .token`) from a debug launch argument, so the layout and `NC-3` are checked on the simulator; updates are sent with `xcrun simctl push` using a `liveactivity` payload from `docs/spec/payloads/`.
