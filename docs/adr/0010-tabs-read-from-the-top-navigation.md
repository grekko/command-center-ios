# The tabs are read from the web's top navigation

Status: accepted 2026-12-17. The pattern is the Main Operator's decision for all their companion apps (chat, 2026-12-16); no fixed last tab (Needs you entry fl1g) and the web's order with Needs you first (j5jn) are their answers.

The Tab Bar's four tabs were fixed in the app (ADR 0009), so a new main page in the Command Center needed an app update. The tabs are now the direct links of the web's top navigation, as in the Depot-App (its ADR 0007 and 0009). This supersedes ADR 0009's `HotwireTabBarController`, the four tabs named in it, and its "Tabs load lazily" except at launch. The rest of ADR 0009 stands.

- **The source is `nav.main > a`.** A page script posts the links (title and `href`, in DOM order) after every Turbo render. A tab is its path (same origin, the query doesn't count); its title is the web's text. A page without such links changes nothing.
- **The web hides the bar in the app** for the user-agent token `CC-App native-nav/`, which the app sends from this change on.
- **The last list is stored** (UserDefaults, `tabs`), so the bar is complete before the first page; a fresh install starts with Needs you, Projects, Chats and Settings. So the app works unchanged while the Command Center serves no `nav.main` yet. Another list rebuilds the bar: a tab whose path stays keeps its Navigator, page and selection.
- **Our own `UITabBarController`**: Hotwire's `HotwireTabBarController` fixes its tabs at creation.
- **The other tabs preload** one at a time after the first signed-in page (`TabPreloader`, the Depot-App's), so the Access login still runs once. A preloaded tab counts as shown then, so opening it half a minute later or more reloads it in place (TB-11).
- **A stack closes only its own modal** (`TabNavigationController`): Hotwire calls `dismiss` at every visit, and a background preload would close the sheet the selected tab has open.
- **Symbols stay in the app**: the four known paths keep theirs, any other tab gets `doc.text`.
- **At most five links on the iPhone**; a sixth would go behind iOS's "More" list, where a Navigator's page doesn't show.
- **The first link is the first tab and the start page**, so the web lists Needs you first. Rejected: the app pinning `/needs_you` first, a special path outside the pattern.
- **No fixed last tab and no ☰**, unlike the Depot-App: every other page is reached from one of the four (Log and Map from Settings), so a ☰ menu would only repeat those links.

Entry points from outside the app still pick their tab by path (`[AppTab].home(for:)`). A tab the web drops falls back to the dashboard's, then the first.

**Against the blueprint** (`rails-companion-ios`, `reference/tabs.md`): the one exception is its fixed last tab with the ☰ menu sheet (its App half 4), kept out by the Main Operator's answer to fl1g. So its limit reads as five web links here, not four plus the fixed tab.
