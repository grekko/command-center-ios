# The app's icon and light or dark follow the Command Center's Theme cookie

Status: proposed, awaiting the Main Operator's approval (Brief of 2026-11-11: "I want the currently selected theme to also set or change the app icon", and the black title on Linear's dark sheet).

The Theme is picked in the Command Center's Dashboard Settings and kept in a permanent `theme` cookie (its ThemesController, its ADR 0009): `default`, `glass`, `linear`, and with the Command Center's change of 2026-11-11 `paper`. The pages render it; the native parts of the app (navigation bar titles, sheets, status bar) followed the iPhone's light or dark setting instead, so Linear, dark whatever the setting, showed black titles on its dark sheets.

Decided:

- **The app reads the cookie, nothing new on the server.** `ThemeFollower` reads `theme` from the web views' cookie store at launch, on every cookie change (`WKHTTPCookieStoreObserver`) and whenever the app comes to the front. A missing or unknown value is Default, as on the server. The cookie name and its values are therefore part of the contract with the Command Center: a Theme renamed there falls back to Default here until the app knows it.
- **Light or dark per Theme.** The window's `overrideUserInterfaceStyle`: Linear `.dark`, Paper `.light`, Default and Glass follow the iPhone. The last Theme seen is kept in `UserDefaults`, so a launch starts in it before the cookie store answers.
- **One Theme Icon per Theme**, as Icon Composer `.icon` files (`App/AppIcon-<Theme>.icon`, alternate icons through `ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES`); Default keeps the primary `AppIcon`. Same robot, the background in the Theme's colours, also in the Home Screen's Dark look (`fill-specializations`): Glass and Linear take their dark backdrops, Paper stays paper (it is always light), Default keeps the system's dark rendition.

Accepted trade-offs:

- iOS confirms every `setAlternateIconName` with an alert ("You have changed the icon for “CC”") that an app can't suppress. The app changes the icon only when it differs from the current one, so the alert shows once per Theme switch, never on launch.
- iOS changes the icon only while the app is in front: a Theme picked in a desktop browser doesn't reach the app at all (the cookie is per browser, as the Theme is), and one picked in the app applies at once.
- A new Theme on the Command Center needs an app release for its icon and its light or dark; until then it shows as Default here (blue icon, the iPhone's setting).
