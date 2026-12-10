# Journey: Move between Projects, Chats and Settings

Persona: the Main Operator, on their iPhone (or the iPad, running the iPhone build). Asked for on 2026-12-10: "a native tab bar […] The tabs first project, second chat. Or chats and third settings."

## Behaviour

CC opens on a native Tab Bar at the bottom with three tabs, left to right: Projects (selected at launch), Chats, Settings. Each tab is a Hotwire Native Navigator with its own stack of pages and its own root page, served by the Command Center for the app (`### Contract`). A page opened in a tab is pushed in that tab; switching tabs keeps each stack as it was. The Access login, the App Lock and the connection error screen behave as before, the first two over the whole app (ADR 0009).

## The tabs

| # | Tab | SF Symbol | Root URL | Root page |
|---|---|---|---|---|
| 1 | Projects | `folder` | `/` | The dashboard's Native Variant without its Dashboard Settings gear: Needs you, Lessons, the Project cards. |
| 2 | Chats | `bubble.left.and.bubble.right` | `/chats` | New: every live managed Session's Session Chat (Orchestrators and Workers), grouped by Project. |
| 3 | Settings | `gearshape` | `/settings` | New: the body of Dashboard Settings as a page (Theme, Improvement Numbers, Needs-you Card on this device, Vitals, Satellites, Quota, API Costs, Log, Map). |

Projects keeps `/` as its root because every Sheet Redirect, `clear_all` on `^/$` and `/refresh_historical_location` lead back to it.

## Acceptance criteria

- **TB-1** Given the app opens signed in, then the Tab Bar shows Projects, Chats, Settings in that order with the symbols above, Projects selected, its root `/` loaded. Chats and Settings load their root the first time they are selected, not at launch (`lazyLoadTabs`).
- **TB-2** Given a page in any tab, when they tap a link to a page that is not a tab root, then it is pushed in the same tab, whatever its path (a Session row on the dashboard pushes its Session Chat in Projects; a row on the Chats page pushes it in Chats). Sheets (the path configuration's `modal` rules) open over the current tab.
- **TB-3** Given any tab, when a link, a form's redirect or an entry point goes to a tab root (`/`, `/chats`, `/settings`, with or without a query), then that tab is selected, its stack pops to its root and the root reloads (a Turbo morph, as `clear_all` does on `/` today); nothing is pushed. A sheet open over the tab it came from closes first (SB-13's Sheet Redirect, unchanged).
- **TB-4** Given the selected tab with pages pushed, when they tap that tab again, then its stack pops to the root; given the root showing, a tap scrolls it to the top.
- **TB-5** Given they switch to another tab and back, then each tab shows the page it showed, at its scroll position, with any typed draft (the Composer's, a Discuss box's).
- **TB-6** Given a page pushed in any tab, then the Tab Bar hides (as in Messages: `hidesBottomBarWhenPushed`) and the back button returns; it shows again on the tab's root. The Session Chat's Composer stays pinned to the bottom as in `NV-9`…`NV-16`.
- **TB-7** Given an entry point from outside the app, then it opens in the tab its path belongs to (`TabArea` in CompanionKit): `/chats` and `/sessions/<id>/chat…` in Chats; `/settings`, `/log` and `/map` in Settings; every other path in Projects. The tab is selected, its Navigator started if it never loaded, and the page is routed there as today (pushed, or a sheet by its rule). Entry points are:
  - an App Push tap (`AP-1`), including from a cold start behind the Access login (`AP-8`);
  - a Needs-you Card tap and its `cc-ios://open?path=…` deep link (`NC-6`, `SB-21`);
  - the Home Screen Actions (`SB-24`): "Needs you" selects Projects at its root; "＋ Change Request" opens its sheet over Projects;
  - the page Access returns to after the login (`landedAt`).
- **TB-8** Given any tab's page load hits the Cloudflare Access login, then the login replaces the whole Tab Bar once (never per tab, never twice: ADR 0002, 0004); after the PIN a fresh Tab Bar opens with Projects at `/` and the page Access returns to routed into its tab (TB-7).
- **TB-9** Given a tab's page fails to load (offline, server down), then that tab shows the connection error screen with Try again (`SB-9`); the other tabs are unaffected.
- **TB-10** Given the App Lock (`SB-23`), then it covers the whole app including the Tab Bar, and unlocking shows the tab that was selected.
- **TB-11** Given they come back after 30 s or more (`SB-22`), then only the selected tab's visible page reloads in place (same exceptions: a sheet open, a form submitting). A tab not selected then reloads its visible page when next selected, if it was last shown 30 s or more ago.
- **TB-12** Given the Settings tab, when they pick a Theme, turn "Needs-you Card on this device" on or off, or switch a Quota account, then the Settings page reloads in place with its notice (the forms' `refresh_or_redirect_to_root` answers the app with `/refresh_historical_location`, which in Hotwire Native 1.3.1 closes any sheet and reloads the top page of that tab's stack without popping it, `NavigationHierarchyController.refresh(via:)`: here `/settings`); the Theme Icon and bar colours follow as in `SB-27`. Log and Map are pushed in the Settings tab.
- **TB-13** Given the Chats page, then each row shows the Session's name, its status dot, and its open Needs you count when it has any; Sessions waiting on the Main Operator come first within a Project. A tap pushes `/sessions/<id>/chat` in Chats (`SB-29`).
- **TB-14** No badge on any tab: the contract has no count for one (the Needs-you Card shows the Needs you count, spec decision 4). A Chats badge would need a count from the Command Center first.
- **TB-15** iPad: the app stays iPhone-only (`TARGETED_DEVICE_FAMILY: "1"`), so on the iPad it runs as the iPhone app with the bottom Tab Bar; no sidebar.
- **TB-16** The app's user agent carries the marker `CC-iOS tab-bar` (`Hotwire.config.applicationUserAgentPrefix`); the Command Center drops the dashboard's Dashboard Settings gear only for a user agent with it, so a build without the Tab Bar keeps Dashboard Settings.
- **TB-17** Manual check, iPhone, signed in, from the running app:
  1. The Tab Bar shows Projects, Chats, Settings; Projects shows the dashboard without the gear at the top right.
  2. Tap a Project's gear: Project Settings opens as a sheet over Projects; swipe it down.
  3. Tap Chats: the list of chats; tap one: it is pushed, the Tab Bar hides, the Composer sits at the bottom. Back.
  4. Tap Settings, pick another Theme: the page reloads with the new colours and the Theme Icon changes. Tap Log: it is pushed in Settings, without the Tab Bar. Back.
  5. Tap Projects, open its Session Chat and type a word. Tap the Needs-you Card (or a chat's push): that chat opens in Chats. Back, tap Projects: the chat with the typed word is still there (TB-5). Back, scroll down, tap Projects again: it scrolls to the top.
  6. In the chat, tap a link to `/` (a Needs you row of the Mac-wide alerts, `SB-35`): Projects is selected at the dashboard.
  7. Send `api-error.apns` (or tap the Needs-you Card): its chat is pushed in Chats.

Checked on the simulator (iPhone 17, iOS 26.5, `bin/stub-server`, 2026-12-10): TB-1 (one Access login; Chats and Settings load on first tap), TB-2, TB-3 (`/settings` and `/` from Chats), TB-4 (scroll to top), TB-5, TB-6, TB-7 (link, push running and cold), TB-8, TB-12 (Theme and Card Device), TB-15 (iPad Pro 11-inch: the iPhone app in a window, bottom Tab Bar). Not checked: TB-9, TB-10, TB-11 (30 s waits). TB-4's pop to root is reached only through an entry point that pushes into the selected tab, since pushed pages hide the Tab Bar (TB-6). Screenshots: `screenshots/tab-bar-projects.png`, `tab-bar-chats.png`, `tab-bar-settings.png`, `tab-bar-ipad.png`.

## Kit tests

`TabArea` (path → tab, TB-7, and which paths are tab roots, TB-3; the bare base URL's empty path is Projects' root) is a pure function in CompanionKit with unit tests. The Projects tab starts at the bare base URL, as the single Navigator did: `/` matches the `clear_all` rule, and a `clear_all` on an empty stack shows nothing. `PathConfigurationTests` keeps its current rules: the Tab Bar adds none.

## Contract

What the Command Center builds for it (Handoff Brief, `tmp/handoff-tab-bar.md` of this work):

- `GET /chats`: the Chats page (TB-13). Native layout, `<title>` "Chats". Pull to refresh and the dashboard's 30 s morph. No path-configuration rule (only `.*`).
- `GET /settings`: the Settings page (TB-12), the Dashboard Settings body as a page, showing the flash notice and alert at its top. `<title>` "Settings". No rule. Its forms keep `refresh_or_redirect_to_root`; in the app that answers `/refresh_historical_location`, which reloads `/settings` with the notice.
- `/` for a user agent with `CC-iOS tab-bar` (TB-16): no Dashboard Settings gear. Without it, unchanged. `/popovers/dashboard-settings` and its `modal_style: medium` rule stay for older builds and browsers.
- Tab roots (`/`, `/chats`, `/settings`) pad their bottom by `env(safe-area-inset-bottom)` (the layout has `viewport-fit=cover`): under the Tab Bar that inset is the bar's height, and without it the last rows sit behind the bar and can't be scrolled out (seen on the stub's `/chats`). On pushed pages it is only the home indicator's 34 pt.
- Nothing else changes: the Session Chat, Popovers, sheets and their redirects stay as they are. Tab switching is the app's (TB-3, TB-7), since Hotwire Native 1.3.1's path configuration has no property for it.
