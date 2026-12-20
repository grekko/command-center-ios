# Journey: Move between Projects, Chats and Settings

Persona: the Main Operator, on their iPhone or iPad. Asked for on 2026-12-10 (the Needs you tab on 2026-12-16, in the Orchestrator's chat: "a fourth tab with only the needs you entries, so I can either Pick, recommended item or decline more quickly without having to walk through the projects first", "put the Needs you tab first, before Projects"); the original: "a native tab bar […] The tabs first project, second chat. Or chats and third settings."

## Behaviour

CC opens on a native Tab Bar at the bottom on iPhone, at the top on iPad (TB-15). Its tabs are the Command Center's Top Navigation (`nav.main > a`, TB-19, ADR 0010), today five, left to right: Needs you (selected at launch), Projects, Chats, Consumption, Settings. Each tab is a Hotwire Native Navigator with its own stack of pages and its own root page, served by the Command Center for the app (`### Contract`). A page opened in a tab is pushed in that tab; switching tabs keeps each stack as it was. The Access login, the App Lock and the connection error screen behave as before, the first two over the whole app (ADR 0009).

## The tabs

Today's Top Navigation, also the list of a fresh install:

| # | Tab | SF Symbol | Root URL | Root page |
|---|---|---|---|---|
| 1 | Needs you | `bell.badge` | `/needs_you` | New: the Command Center's Needs you page, every open Needs you entry in one sorted list, each run of entries from one Session under a heading link "<Project> · <Session name>" (`TB-18`). |
| 2 | Projects | `folder` | `/` | The dashboard's Native Variant without its Dashboard Settings gear: Needs you, Lessons, the Project cards. |
| 3 | Chats | `bubble.left.and.bubble.right` | `/chats` | New: every live managed Session's Session Chat (Orchestrators and Workers), grouped by Project. |
| 4 | Consumption | `chart.bar` | `/consumption` | The Command Center's Consumption page: where the Claude quota went. |
| 5 | Settings | `gearshape` | `/settings` | New: the body of Dashboard Settings as a page, in the Command Center's groups: Usage (Quota, API Costs), Core and Satellites (Vitals), Improvement Numbers, This device (Theme, Needs-you Card on this device), More (Log, Map). |

Projects keeps `/` as its root because every Sheet Redirect, `clear_all` on `^/$` and `/refresh_historical_location` lead back to it.

## Acceptance criteria

- **TB-1** Given the app opens signed in, then the Tab Bar shows Needs you, Projects, Chats, Consumption (`chart.bar`, `/consumption`), Settings in that order with the symbols above, Needs you selected, its root `/needs_you` loaded. Projects, Chats, Consumption and Settings don't load at launch but after it (TB-20), or at once when selected first; Projects starts at the bare base URL, as before.
- **TB-2** Given a page in any tab, when they tap a link to a page that is not a tab root, then it is pushed in the same tab, whatever its path (a Session row on the dashboard pushes its Session Chat in Projects; a row on the Chats page pushes it in Chats). Sheets (the path configuration's `modal` rules) open over the current tab.
- **TB-3** Given any tab, when a link, a form's redirect or an entry point goes to a tab root (today `/needs_you`, `/`, `/chats`, `/consumption`, `/settings`, with or without a query), then that tab is selected, its stack pops to its root and the root reloads (a Turbo morph, as `clear_all` does on `/` today); nothing is pushed. Exception: a link to a tab's own root with a query, followed in that tab (the Consumption page's `/consumption?range=30d&by=model` switches), is a visit that replaces the page: no tab switch, no extra back entry. A query link from another tab still switches. That includes a link to `/needs_you` from a page pushed in that tab. (The page's own 303 after a button is a same-URL Turbo refresh in the page and never reaches this rule.) A sheet open over the tab it came from closes first (SB-13's Sheet Redirect, unchanged).
- **TB-4** A tap on the selected tab, with a page pushed in it, pops back to the tab's root (UIKit's own re-tap behaviour; the iPad's top Tab Bar stays over pushed pages, TB-6, so the tab is tapped there); on the root it scrolls to the top.
- **TB-5** Given they switch to another tab and back, then each tab shows the page it showed, at its scroll position, with any typed draft (the Composer's, a Work Item's edit form).
- **TB-6** Given a page pushed in any tab, then on iPhone the Tab Bar hides (as in Messages: `hidesBottomBarWhenPushed`) and shows again on the tab's root; on iPad the top Tab Bar stays over pushed pages (Apple's iPad idiom: `hidesBottomBarWhenPushed` doesn't touch it; ADR 0011); the back button returns on both. The Session Chat's Composer stays pinned to the bottom as in `NV-9`…`NV-16`.
- **TB-7** Given an entry point from outside the app, then a sheet open in any tab closes first, and it opens in the tab its path belongs to (`[AppTab].home(for:)` in CompanionKit): a tab's own root in that tab; every `/sessions/…` path in Chats; `/log` and `/map` in Settings; every other path in Projects; without that tab, Projects', else the first. The tab is selected, its Navigator started if it never loaded, and the page is routed there as today (pushed, or a sheet by its rule). Entry points are:
  - an App Push tap (`AP-1`), including from a cold start behind the Access login (`AP-8`);
  - a Needs-you Card tap, which opens `/needs_you` (`NC-6`), and the `cc-ios://open?path=…` deep link (`SB-21`);
  - the Home Screen Actions (`SB-24`): "Needs you" selects Needs you at its root; "＋ Change Request" opens its sheet over Projects;
  - the page Access returns to after the login (`landedAt`).
- **TB-8** Given any tab's page load hits the Cloudflare Access login, then the login replaces the whole Tab Bar once (never per tab, never twice: ADR 0002, 0004); after the PIN a fresh Tab Bar opens with Needs you at `/needs_you` and the page Access returns to routed into its tab (TB-7).
- **TB-9** Given a tab's page fails to load (offline, server down), then that tab shows the connection error screen with Try again (`SB-9`); the other tabs are unaffected.
- **TB-10** Given the App Lock (`SB-23`), then it covers the whole app including the Tab Bar, and unlocking shows the tab that was selected.
- **TB-11** Given they come back after 30 s or more (`SB-22`), then only the selected tab's visible page reloads in place (same exceptions: a sheet open, a form submitting). A tab not selected then reloads its visible page when next selected, if it was last shown 30 s or more ago.
- **TB-12** Given the Settings tab, when they pick a Theme, turn "Needs-you Card on this device" on or off, or switch a Quota account, then the Settings page reloads in place with its notice (the forms' `refresh_or_redirect_to_root` answers the app with `/refresh_historical_location`, which in Hotwire Native 1.3.1 closes any sheet and reloads the top page of that tab's stack without popping it, `NavigationHierarchyController.refresh(via:)`: here `/settings`); the Theme Icon and bar colours follow as in `SB-27`. Log and Map are pushed in the Settings tab.
- **TB-13** Given the Chats page, then each row shows the Session's name, its status dot, and its open Needs you count when it has any; Sessions waiting on the Main Operator come first within a Project. A tap pushes `/sessions/<id>/chat` in Chats (`SB-29`).
- **TB-14** No badge on any tab: the contract has no count for one (the Needs-you Card shows the Needs you count, spec decision 4). A Chats badge would need a count from the Command Center first.
- **TB-15** iPad (ADR 0011): the app is native on iPad (`TARGETED_DEVICE_FAMILY: "1,2"`, the Needs-you Card extension too), as the Depot-App (its ADR 0005 to 0008): all four orientations and resizable windows, no `UIRequiresFullScreen`, no `sizeRestrictions`; the Tab Bar at the top (`mode = .tabBar`, no sidebar); a page's title at the bar's leading edge (`navigationItem.style = .editor`), since the top Tab Bar takes the centre; sheets as centred panels (the `modal_style` `medium` sheet, ＋ Change Request, drops its medium detent on iPad: `TabNavigationController.present`); pushed pages keep the top Tab Bar (TB-6). The iPad's top Tab Bar draws no tab images; no tab carries a badge (TB-14), so there is no dot to replace one. The iPad decides the window size (Settings › Multitasking & Gestures): in "Windowed Apps" it opens as the Main Operator last sized it.
- **TB-16** removed on 2026-12-10: the user-agent marker `CC-iOS tab-bar` only told the Command Center to hide the gear, which no app gets now.
- **TB-17** Manual check, iPhone, signed in, from the running app:
  0. The app opens on Needs you: its entries (or "Nothing needs you") above the Tab Bar. Go with the recommendation on one: it disappears, the tab stays. Tap a heading link: the chat is pushed, the Tab Bar hides; Back.
  1. The Tab Bar shows Needs you, Projects, Chats, Settings; Projects shows the dashboard without the gear at the top right.
  2. Tap a Project's gear: Project Settings opens as a sheet over Projects; swipe it down.
  3. Tap Chats: the list of chats; tap one: it is pushed, the Tab Bar hides, the Composer sits at the bottom. Back.
  4. Tap Settings, pick another Theme: the page reloads with the new colours and the Theme Icon changes. Tap Log: it is pushed in Settings, without the Tab Bar. Back.
  5. Tap Projects, open its Session Chat and type a word. Tap a chat's App Push: that chat opens in Chats. Back, tap Projects: the chat with the typed word is still there (TB-5). Back, scroll down, tap Projects again: it scrolls to the top.
  6. In the chat, tap a link to `/` (a Needs you row of the Mac-wide alerts, `SB-35`): Projects is selected at the dashboard.
  7. Send `api-error.apns`: its chat is pushed in Chats. Tap the Needs-you Card (`-startCard YES`): the Needs you tab is selected at its root.
- **TB-18** Given the Needs you tab (the contract, `README.md` "The Needs you page"), then: (a) it is selected at launch, also after the Access login (TB-8); (b) Go with, Decline, Pick, Decline every option and Dismiss on an entry answer, and the page's 303 back to `/needs_you` leaves the entry gone, the tab selected and nothing pushed (the 303 and the live refresh are same-URL visits that Turbo refreshes in the page; they never reach the app's router); (c) the page morph-refreshes itself over Action Cable, and the 30 s reload on resume (TB-11) is the same `replace` visit a morph refresh is, so the two do not fight; (d) a heading link "<Project> · <Session name>" pushes that Session Chat in the Needs you tab (TB-2) with the Tab Bar hidden (TB-6); Back returns to the page. A Needs-you Card tap opens this tab (`NC-6`); App Pushes keep opening what they opened (`AP-1`).

Checked on the simulator (iPhone 17, iOS 26.5, `bin/stub-server`, 2026-12-10): TB-1 (one Access login; Chats and Settings load on first tap), TB-2, TB-3 (`/settings` and `/` from Chats), TB-4 (scroll to top), TB-5, TB-6, TB-7 (link, push running and cold), TB-8, TB-12 (Theme and Card Device), TB-15 (iPad Pro 11-inch: the iPhone app in a window, bottom Tab Bar; replaced by the native iPad layout on 2026-12-19, ADR 0011). Not checked: TB-9, TB-10, TB-11 (30 s waits). Screenshots: `screenshots/tab-bar-projects.png`, `tab-bar-chats.png`, `tab-bar-settings.png`, `tab-bar-ipad.png`.

Checked on the iPad simulator (iPad Pro 11-inch (M5), iOS 27.3, `bin/stub-server`, 2026-12-19, ADR 0011): TB-15 in portrait and landscape (top Tab Bar, no sidebar, title at the leading edge; Projects history sheet and the `medium` ＋ Change Request sheet as centred panels), TB-6 (the top Tab Bar stays over a pushed chat, with Back) and TB-4 (tap on Needs you over the pushed chat pops to its root). Screenshot: `screenshots/tab-bar-ipad.png`.

- **TB-19** Given a page with `nav.main > a` links, then the Tab Bar is those links, titled with the web's text, in the web's order, and the app opens on the first (so the web lists Needs you first); there is no fixed tab of the app's own. The web hides the bar in the app. A path is a tab once, without a trailing slash; a link to another origin or without text is left out. Another list rebuilds the bar: a tab whose path stays keeps its page and stays selected; when the selected tab is gone, the first one shows; a new tab gets `doc.text` as its symbol. A page without such links changes nothing. The list is stored, so after a relaunch its tabs are there before the first page. At most five links: a sixth goes behind iOS's "More".
- **TB-20** Given the selected tab's signed-in page has rendered, then the other tabs load their root one at a time in the background, in tab order, so a first tap shows the page at once. A failed one doesn't stall the rest; a tab that already has a page isn't loaded again; a new tab preloads once it appears. A preload closes no sheet. A tab opened half a minute or more after its preload reloads in place (TB-11).

## Kit tests

`AppTab` (the tabs from the page and across a relaunch, TB-19), `[AppTab].home(for:)` (path → tab, TB-7), `root(of:)` and `switchTarget` (the tab a root link switches to, TB-3; the bare base URL's empty path is Projects' root) and `TabPreloader` (TB-20) are pure functions in CompanionKit with unit tests. The Projects tab starts at the bare base URL, as the single Navigator did: `/` matches the `clear_all` rule, and a `clear_all` on an empty stack shows nothing. `PathConfigurationTests` keeps its current rules: the Tab Bar adds none.

## Contract

What the Command Center builds for it:

- `nav.main` in the layout (TB-19, not built yet: Handoff of 2026-12-16): direct `<a>` children, today Needs you `/needs_you`, Projects `/`, Chats `/chats`, Consumption `/consumption`, Settings `/settings`. A link's whole text is the tab's title, so no count or badge inside it. At most five. Hidden by CSS, not left out, when the user agent contains `CC-App native-nav/`.

- `GET /chats`: the Chats page (TB-13). Native layout, `<title>` "Chats". Pull to refresh and the dashboard's 30 s morph. No path-configuration rule (only `.*`).
- `GET /settings`: the Settings page (TB-12), the Dashboard Settings body as a page, showing the flash notice and alert at its top. `<title>` "Settings". No rule. Its forms keep `refresh_or_redirect_to_root`; in the app that answers `/refresh_historical_location`, which reloads `/settings` with the notice.
- `/` in the Native Variant: no Dashboard Settings gear; browsers keep their dialog. The marker (TB-16), the `/popovers/dashboard-settings` rule and its sheet were removed on 2026-12-10 (Command Center `2217b389`).
- Tab roots (`/`, `/chats`, `/settings`) pad their bottom by `env(safe-area-inset-bottom)` (the layout has `viewport-fit=cover`): under the Tab Bar that inset is the bar's height, and without it the last rows sit behind the bar and can't be scrolled out (seen on the stub's `/chats`). On pushed pages it is only the home indicator's 34 pt.
- Nothing else changes: the Session Chat, Popovers, sheets and their redirects stay as they are. Tab switching is the app's (TB-3, TB-7), since Hotwire Native 1.3.1's path configuration has no property for it.
