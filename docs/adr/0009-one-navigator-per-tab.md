# One Navigator per tab, the Access login above the tabs

Status: accepted 2026-12-10 by the Main Operator (spec `tab-bar.md`, "approve as written"). ADR 0010 supersedes the fixed list of tabs, `HotwireTabBarController` and the lazy loading after launch.

The Tab Bar (Needs you, Projects, Chats, Settings; the Needs you tab added 2026-12-16) is Hotwire Native 1.3.1's `HotwireTabBarController`: one Navigator per tab, each with its own stack, rather than one Navigator whose root page changes with the selected tab. Each tab keeps what was pushed and typed in it (a chat's draft in Chats while the Main Operator looks at Settings), which is what a tab bar promises on iOS; the cost is that everything `AppRouter` did with its one Navigator (the 30 s refresh, the form spinner, sheets, pending push targets) now goes through the selected tab's.

- **The Access login sits above the tabs.** It replaces the whole Tab Bar as the window's root, as it replaced the single Navigator before (ADR 0004), and a fresh Tab Bar follows the login. Tabs load lazily (`lazyLoadTabs: true`): with all four loading at launch, each would hit Access and ask for the login.
- **Only the four root pages switch tabs.** Every other link pushes in the tab it was tapped in, as in iOS's own apps. Entry points from outside the app (App Push, Needs-you Card, Home Screen Actions, the page after the login) pick their tab by path instead (`TabArea` in CompanionKit). Hotwire Native's path configuration has no property for switching tabs, so this is the app's code, not a server rule.
- **iPhone only.** The iPad runs the iPhone build, so it shows the same bottom Tab Bar. An iPad sidebar would mean making the app universal, a separate decision.
