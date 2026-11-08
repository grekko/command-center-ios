# Journey: Native controls in the web UI (Start in ＋ Task, a Worker's actions)

Persona: the Main Operator. Screens: the ＋ Task sheet and a Worker card on the dashboard. Approved 2026-11-08 ("do all of them 1 to 8"); Brief `docs/briefs/bridge-components.md`.

Two Hotwire Native bridge components, in the shapes of Hotwire Native's demo app (`form` and `menu`; hotwire-native-ios `Demo/Bridge`, hotwire-native-demo `app/javascript/controllers/bridge`). The Command Center marks up its pages with `bridge--form` and `bridge--menu` (Handoff #491, `docs/briefs/handoff-hotwire-native-alignment.md` items 3 and 4); without that markup, and in a browser, the pages stay as they are.

Messages:
- `form`: `connect` `{submitTitle}` (the native button's tap replies to it; the page clicks its submit button), `submitDisabled`, `submitEnabled`.
- `menu`: `display` `{title?, items: [{title, index, destructive?}], source?}`, reply `{selectedIndex}`; the page clicks that item. `destructive` is the Command Center's addition to the demo's shape (`true` or `"true"`); `title` and `source` may be missing.

## Acceptance criteria

- **NV-1** Given a sheet whose form carries `bridge--form` (＋ Task first), when it has loaded, then its submit button shows as a prominent native button on the right of the sheet's bar, titled as the web button ("Start"), and the web button is hidden.
- **NV-2** Given they tap it, then the form is submitted as if the web button were tapped (its validation included), and until the answer is in the native button is greyed out and a swipe down can't close the sheet: no second submit, no lost answer.
- **NV-3** Given the answer closes the sheet, then a short success haptic plays. Closing the sheet without submitting, or by a swipe, plays none. A failed start also answers with a redirect that closes the sheet (`SB-16`), so it plays the haptic too; the alert on the card tells it apart.
- **NV-4** Given a Worker card with `bridge--menu`, when they tap its menu trigger, then a native menu (action sheet; a popover at the trigger on iOS 26 and later) lists its actions (End, Stop, Restart, …), End and Stop in red, the drawer's own buttons hidden.
- **NV-5** Given they choose an item, then the page clicks that action's element; an action with `data-turbo-confirm` (End, Stop) asks first with the native alert Hotwire Native shows for it, so the app adds no confirmation of its own. Cancel in that alert does nothing.
- **NV-6** Given the page sends a `display` without `title`, `source` or `destructive`, then the menu still shows (untitled, anchored to the page, items in the default style).
- **NV-7** Manual check, iPhone (needs #491 deployed): with the TestFlight build installed and signed in, open a Project's ＋ Task; "Start" sits in the sheet's bar. Type a Brief and tap it: it greys out, the sheet can't be swiped away, then it closes with a short tap of the haptic and the dashboard shows the notice.
- **NV-8** Manual check, iPhone (needs #491 deployed): on the dashboard, tap a Worker card's menu trigger: the menu lists its actions with End and Stop in red. Choose Stop: the "Stop …?" alert asks; Cancel leaves the Worker running, OK stops it.

## Kit tests

`FormSubmission` (NV-2, NV-3: connect, send, answer, reconnect after a 422) and the message data `FormConnect`, `MenuDisplay`, `MenuSelection` (NV-4 to NV-6: the demo's shape and the Command Center's) in `BridgeTests.swift`.
