# Journey: Native controls in the web UI (Start in ＋ Change Request, a Worker's actions)

Persona: the Main Operator. Screens: the ＋ Change Request sheet, a Worker's Change Request row and a Stray's Session row on the dashboard. Approved 2026-11-08 ("do all of them 1 to 8"); built in `cd9949c`.

Two Hotwire Native bridge components, in the shapes of Hotwire Native's demo app (`form` and `menu`; hotwire-native-ios `Demo/Bridge`, hotwire-native-demo `app/javascript/controllers/bridge`). The Command Center marks up its pages with `bridge--form` and `bridge--menu` (Handoff #491, items 3 and 4, deployed 2026-11-08); without that markup, and in a browser, the pages stay as they are. Sheet forms answer the app with a redirect to `/refresh_historical_location`, `?alert=1` when they failed: Hotwire Native closes the sheet and refreshes the page behind.

Messages:
- `form`: `connect` `{submitTitle}` (the native button's tap replies to it; the page clicks its submit button), `submitDisabled`, `submitEnabled`.
- `menu`: `display` `{title, items: [{title, index, destructive}], source: {x, y, width, height}}`, reply `{selectedIndex}`; the page clicks that item. `destructive` is the Command Center's addition to the demo's shape; the app also accepts `"true"`, and a missing `title`, `source` or `destructive`.

## Acceptance criteria

- **NV-1** Given a sheet whose form carries `bridge--form` (＋ Change Request first), when it has loaded, then its submit button shows as a prominent native button on the right of the sheet's bar, titled as the web button ("Start"), and the web button is hidden.
- **NV-2** Given they tap it, then the form is submitted as if the web button were tapped (its validation included), and until the answer is in the native button is greyed out and a swipe down can't close the sheet: no second submit, no lost answer.
- **NV-3** Given the answer closes the sheet, then a short success haptic plays. A failed start (`?alert=1`, `SB-16`), closing the sheet without submitting, or a swipe after a send that failed plays none.
- **NV-4** Given a row with `bridge--menu` (a Worker's Change Request row, `_change_request.html.erb`; a Stray's Session row, `_session.html.erb`), when they tap its menu trigger, then a native menu (a popover at the trigger on iOS 26 and later, an action sheet before) lists its drawer's action, in red: End for a Worker, Stop for a Stray Session. The drawer itself is hidden.
- **NV-5** Given they choose an item, then the page clicks that action's element; an action with `data-turbo-confirm` (End, Stop) asks first with the native alert Hotwire Native shows for it, so the app adds no confirmation of its own. Cancel in that alert does nothing.
- **NV-6** Given the page sends a `display` without `title`, `source` or `destructive`, then the menu still shows (untitled, anchored to the page, items in the default style).
- **NV-7** Manual check, iPhone: with the TestFlight build installed and signed in, open a Project's ＋ Change Request; "Start" sits in the sheet's bar. Type a Brief and tap it: it greys out, the sheet can't be swiped away, then it closes with a short tap of the haptic and the dashboard shows the notice.
- **NV-8** Manual check, iPhone: on the dashboard, tap a Change Request row's menu trigger: the menu shows End in red. Choose it: the "End Worker …?" alert asks; Cancel leaves the Worker running. (OK ends it; try that on a Worker that is done.)

## The Composer (Session Chat)

A third component, `composer`, for the Session Chat's form (`bridge--composer`; Brief #1141, the Command Center's `docs/plans/native-session-chat.md`, "The Composer contract"). Messages: `connect` `{sessionId, placeholder}` once per page load; the reply to it `{text, images: []}` on each Send (`images` stays empty until the photo button, stage 3); `sent` `{ok}` when the page's POST ends (`ok: true` also when the Send Queue holds the send); `edit` `{text}` when the Send Queue's Edit takes a queued send back (agreed with the Command Center via Handoff, after the plan). The page hides its whole form under `composer`, its photo field included, so until stage 3 photos are sent from a browser.

- **NV-9** Given a Session Chat loads in the app, then a native bar sits at the bottom: a text box with the page's placeholder in a fixed 17 pt, and Send (greyed out while the text is empty). The web view ends above it; the page's own form is hidden. A web text field that still had the keyboard as the chat came (Discuss in a Proposal's sheet) gives it up, so the bar starts at the bottom, not held up by it, also when Discuss is tapped with the keyboard still open.
- **NV-10** Given they tap the text box, then the keyboard opens under the bar, the page doesn't move, and the last message stays visible (the page re-pins on the web view's resize). The text box grows with its text to six lines, then scrolls. Return is a new line. In landscape the text box gives way first: at least 80 pt of the page stays visible under the navigation bar.
- **NV-11** Given they tap Send (or press Cmd+Return on a hardware keyboard), then the text goes to the page as the reply to `connect` and Send greys out until `sent`; the text box stays editable. On `{ok: true}` the text and the draft are cleared, unless the text changed since the tap (then it stays). On `{ok: false}` both stay and the page shows why above the bar (a `!` command while the Session works).
- **NV-12** Given the keyboard is open, when they swipe down on the conversation, then the keyboard follows the finger away (`keyboardDismissMode = .interactive` on the web view's scroll view, set only while the chat is on screen).
- **NV-13** Given they leave a written text unsent (back, another app, the app killed), then the same Session's chat shows it again; another Session's chat has its own draft.
- **NV-14** Given a build without `composer` or a browser, then the page keeps its own text box (the Command Center's side).
- **NV-15** Manual check, iPhone: in a Session Chat, write a long message with the keyboard open and send it. Nothing jumps, the last message stays visible, the Session gets it. Send `!status` while the Session works: the text stays and the page says why.
- **NV-16** Manual check, iPad (the iPhone build, run on the iPad): the same bar shows; with a hardware keyboard Cmd+Return sends.
- **NV-17** Given a send in the Send Queue, when they tap its Edit, then its text goes into the Composer after the text already there (a new line between, as the web text box takes it), the draft keeps it, and the text box has the keyboard with the cursor at the end. Without it the text would go into the hidden web form and be lost at the next Send.

## Kit tests

`FormSubmission` (NV-2, NV-3: connect, send, answer, reconnect after a 422, success or `alert=1`) and the message data `FormConnect`, `MenuDisplay`, `MenuSelection` (NV-4 to NV-6: the demo's shape and the Command Center's) in `BridgeTests.swift`; for the Composer `ComposerConnect`, `ComposerSent`, `ComposerSend` (`images` always present) and `ComposerSending` (NV-11: clear only the text that went out, a refusal or a stale `sent` clears nothing) and `ComposerDrafts` (NV-13); `ComposerState` (NV-9, NV-13: a new Session loads its draft, a reload of the same one keeps the text, both free Send) and `ComposerEdit` (NV-17).
