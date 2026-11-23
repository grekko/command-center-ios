# Journey: Sign in and browse the web UI

Persona: the Main Operator, on their iPhone with iOS 26 or later. Screens: the live pages of cc.grekko.de (dashboard `/`, Project `/projects/:id`, history `/projects/:id/history`) and the Cloudflare Access login.

## Behaviour

The app opens on the dashboard of cc.grekko.de in a Hotwire Native web view. The first time, Cloudflare Access sits in front: its email one-time-PIN login shows inside the app, and the Access cookie it sets is kept for the Access session (30 days, set by #459). Every page and form of the web UI works as in Safari; links leave the app only for other sites. Once a signed-in page has loaded, the app asks for notification permission (once), registers for App Pushes and posts its tokens to the Command Center on every launch.

## States

- First launch, not signed in: Access login page.
- Signed in: dashboard; pushed pages have a back button and the page's `<title>` as title.
- Access session expired: the next load shows the Access login again; after it, the app returns to the page that was asked for (Access's `redirect_url`).
- Offline or server down: connection error screen with Try again.
- Notifications denied: the app works as a browser; no prompt again (iOS Settings changes it).

## Acceptance criteria

- **SB-1** Given a fresh install, when the Main Operator opens the app, then the Access login of `grekko.cloudflareaccess.com` shows inside the app (not in Safari), and after entering the PIN the dashboard `/` shows.
- **SB-2** Given the Main Operator signed in, when they quit the app and open it again (within the Access session), then the dashboard shows without a login.
- **SB-3** Given the dashboard, when they tap a Project, then its page is pushed with a back button; when they go back, the dashboard shows at its scroll position.
- **SB-4** Given any page, when they submit a form that redirects back to the same page (e.g. Approve, Dismiss, Run mode), then the page updates in place and no new screen is pushed.
- **SB-5** Given a page with a link to another host (a Session's claude.ai Remote Control link, a GitHub link), when they tap it, then it opens outside the app (`UIApplication.open`: the Claude app for claude.ai links if installed, else Safari), and the app stays on its page.
- **SB-6** Given the Main Operator signed in once, when the app sends a native request to `/native/*` (also in a cold background launch with no page loaded), then it first copies the cookies of cc.grekko.de from `WKWebsiteDataStore.default().httpCookieStore` into the request, so it carries the `CF_Authorization` cookie (checked on the live server: `POST /native/devices` answers 2xx, not a redirect to Access).
- **SB-7** Given the first signed-in page load, then the app asks for notification permission once (alert, sound, badge not requested); on Allow it registers for remote notifications and posts `POST /native/devices {apns_token, environment}` as soon as it has the APNs token, and again with `push_to_start_token` when that arrives or changes (`NC-2`; it may never arrive, e.g. Live Activities off in Settings, and registration must not wait for it); on every later launch it posts again (upsert).
- **SB-8** Given a native request whose answer is a redirect away from cc.grekko.de or a 200 that isn't JSON, then the Kit classifies it as "needs login", never as success, and the app retries the registration after the next signed-in page load.
- **SB-9** Given no network, when the app opens, then the connection error screen shows "Can't reach the Command Center" with Try again, which reloads the page.
- **SB-10** Given a page, when they pull down, then it reloads.
- **SB-11** Given a Debug build started with `-baseURL http://localhost:4567`, then the app uses the stub server instead of cc.grekko.de; a Release build ignores the argument (no such code in the binary).
- **SB-12** Given a form submission that takes a while (＋ Change Request answers only once its Worker started, seconds), then a spinner shows over the page until the answer is in. Turbo's own progress bar belongs to the browser adapter and doesn't show under Hotwire Native.
- **SB-13** Given the dashboard, when they tap something that opens a Popover (e.g. a Proposal, the Theme or Quota switch), then it opens as a sheet over the dashboard (path `^/popovers/`, `path-configuration.md`), not a pushed page; a swipe down closes it; when they submit a form in it (Approve, Dismiss), the sheet closes and the dashboard shows the notice, the dashboard staying on screen until its new content replaces it, never a blank page (a redirect to `/` closes it but loses the notice; see `path-configuration.md`).
- **SB-14** Given a short Popover (Dashboard Settings, Quota, Improvement Numbers, a Worker's info "i"), when it opens, then its sheet is half height and can be pulled up to full height; a Lesson or Proposal opens full height.
- **SB-15** Given a Project card, when they tap its gear (Project Settings) or its clock (Work History), then the page opens as a sheet over the dashboard, not a pushed page; its forms keep it open and show their notice in it; a swipe down closes it.
- **SB-16** Given a Project card, when they tap ＋ Change Request, then a half-height sheet opens with the Brief, the Worker target and Start; Start closes it and the dashboard shows the notice; a failed start closes it too, shows the alert on the card and keeps the typed Brief as a draft. After a successful Start the next ＋ Change Request opens empty: the sheet closes without rendering, so the Command Center's keep-draft drops the draft on the `/refresh_historical_location` answer unless it carries `?alert` (#491). In a browser ＋ Change Request still unfolds its form in the card.
- **SB-17** Given any sheet (a Popover, Project Settings, Work History, ＋ Change Request), then its first line sits 16 pt below the sheet's bar, the gap its sides have, not flush against or under the bar.
- **SB-18** Given any page, sheets above all, when it has loaded, then its bar shows that page's own title, never the previous page's: Work History, closed, then a Proposal shows "Proposal…", and so does a Proposal opened first from the dashboard.
- **SB-19** Given a sheet whose first load the server redirects out of the sheet (before #492, a Proposal's App Push tapped after the Proposal was decided: `/popovers/<id>` redirected to `/`, then `/recede_historical_location`), then the sheet closes and the dashboard shows, never the dashboard inside the sheet. Hotwire Native 1.3.1 follows a cold boot's redirect without proposing it: `/` showed the dashboard inside the sheet, turbo-rails' `/recede_historical_location` (a page without Turbo) spun for 30 s and ended in "Can't reach the Command Center". The app routes where the redirect points as soon as WebKit follows it.
- **SB-20** Given Work History in its sheet, when they search (`/projects/<id>/history?q=…`), then the results show in the sheet, not as a page pushed under it: the sheet rules match a query string too (Hotwire Native matches path and query, `matchQueryStrings`).
- **SB-21** Given a link that launched the app (the Needs-you Card) pointing at a sheet, then the sheet opens over the dashboard.
- **SB-22** Given a page, when they come back to the app after at least 30 s away, then the page reloads in place (a Turbo morph, scroll kept, no blank frame); not while a sheet is open (it may hold a typed draft) or a form is submitting. Back sooner, nothing reloads.
- **SB-23** Given they come back after five minutes or more away, then the App Lock covers the app and asks for Face ID (or the passcode) before it shows any page; cancelled, the cover stays with an "Unlock CC" button. It stays locked across trips out and back and a relaunch until unlocked. Whenever the app is not active (background, app switcher, Control Center) the cover hides it. A Face ID error other than "no passcode set" keeps the cover. Pushes, the Needs-you Card and Home Screen Actions open their page behind the cover. Debug builds take a shorter timeout: `defaults write de.grekko.cc-ios lockAfter <seconds>`.
- **SB-24** Given a long press on the CC icon, then two Home Screen Actions show: "Needs you" opens the dashboard; "＋ Change Request" opens the ＋ Change Request sheet of the Project whose ＋ Change Request opened last in the app, the dashboard while none has. Both work from a cold start and wait behind the Access login like an App Push (`AP-8`).
  - Simulator check (iPhone 17, iOS 26.5, stub server, 2026-11-24, after the rename): the long press shows "Needs you", "＋ Change Request"; with the app quit after opening Project 1's ＋ Change Request, tapping "＋ Change Request" asked for the App Lock, then opened that Project's ＋ Change Request sheet (bar title "＋ Change Request", Start).
- **SB-25** The app loads the Command Center's path configuration from `/native/path_configuration/ios_v1.json` (`path-configuration.md`); while that 404s, the bundled copy applies and every page opens as before.
- **SB-26** Manual check, iPhone, starting from the installed TestFlight build, signed in:
  1. On the dashboard, switch to another app for a minute and back: the dashboard updates in place without going white.
  2. Open ＋ Change Request on a Project, type a few words, switch away for a minute and back: the words are still there.
  3. Lock the iPhone for six minutes, unlock it and open CC: the cover asks for Face ID; after it, the dashboard shows. With CC in front, swipe up and hold into the app switcher: CC's card shows the cover, no page; force-quit it there, wait six minutes and open CC: Face ID asks again.
  4. Cancel Face ID on the cover: the cover stays; tap "Unlock CC": Face ID asks again.
  5. Force-quit CC, long-press its icon, tap "＋ Change Request": the app opens with the ＋ Change Request sheet of the Project from step 2. Force-quit again and tap "Needs you": the dashboard opens.
  6. In Dashboard Settings pick Linear: iOS says "You have changed the icon for “CC”" once, the Home Screen shows the dark Linear icon, and a sheet's title (Work History) reads white on dark even with the iPhone in light mode. Pick Paper with the iPhone in dark mode: the Paper icon, and sheets stay light with dark titles. Pick Default: the blue icon again. Relaunching CC shows no icon alert.
- **SB-27** Given a Theme picked in Dashboard Settings (the Command Center's `theme` cookie in the web view), then CC shows that Theme's Theme Icon: Default the blue primary icon, Glass a pastel one, Linear a near-black indigo one, Paper an off-white one; and its native bars (titles, sheets, status bar) are dark under Linear and light under Paper whatever the iPhone's setting, and follow the iPhone under Default and Glass. A missing or unknown value counts as Default. The switch applies as soon as the cookie changes, and again whenever CC comes to the front (iOS changes an icon only then); iOS confirms each icon change with an alert, so CC changes it only when it differs (ADR 0007).

## Kit tests

`SB-5`'s link decision (in app, Access login in app, external) and `SB-8`'s response classification are pure functions in CompanionKit with unit tests. A Kit test reads the bundled `App/path-configuration.json` and checks its sheet rules (`SB-13` to `SB-16`, `SB-20`). `AppReturn` (the refresh threshold and the App Lock's state, `SB-22`, `SB-23`) and `HomeScreenAction` (the last Project's choice, `SB-24`) are Kit tests too.

`SB-27`'s mapping (cookie value to Theme, icon name and light or dark) is `Theme` in CompanionKit, tested in `ThemeTests`.
