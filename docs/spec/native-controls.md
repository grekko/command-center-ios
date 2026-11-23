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

## Kit tests

`FormSubmission` (NV-2, NV-3: connect, send, answer, reconnect after a 422, success or `alert=1`) and the message data `FormConnect`, `MenuDisplay`, `MenuSelection` (NV-4 to NV-6: the demo's shape and the Command Center's) in `BridgeTests.swift`.
