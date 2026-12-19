# The iPad gets the Depot-App's layout: native, top Tab Bar, no sidebar

Status: accepted 2026-12-19 by the Main Operator ("All ios apps in the CC using hotwire native should replicate the ipad layout configuration from the Depot iOS App", chat). Supersedes ADR 0009's "iPhone only" bullet and spec TB-15; the rest of ADR 0009 and ADR 0010 stand.

CC ran as the iPhone app in a phone-sized window on the Main Operator's iPad. It now follows the Depot-App (its ADR 0005 to 0008), changing only what differed:

- **Native on iPad.** `TARGETED_DEVICE_FAMILY` is `1,2` for the app and the Needs-you Card extension. The app allows all four orientations on iPad (`UISupportedInterfaceOrientations~ipad`) and resizable windows: no `UIRequiresFullScreen`, no `sizeRestrictions`. The Depot checked on the iPadOS 27 simulator that neither makes a windowed app fill the screen; the iPad's own multitasking setting decides the window size.
- **Tabs at the top, no sidebar.** Already so: our `TabBarController` sets `mode = .tabBar` (ADR 0010), and `UITab` puts the bar at the top in a regular-width iPad window.
- **The title at the leading edge.** `PageViewController` sets `navigationItem.style = .editor` on iPad, as the Depot's page controller does: the top Tab Bar takes the navigation bar's centre.
- **Sheets as centred panels.** Hotwire's modal stacks and the system's pickers present as page sheets, which iPad draws centred. The one exception was `modal_style: medium` (＋ Change Request, `/projects/<id>/tasks/new`): Hotwire gives it a medium and a large detent, and a regular-width iPad docks a detented sheet at the bottom (QA, simulator). `TabNavigationController.present` (every Navigator's stack) sets the large detent alone on iPad, so it is the same centred page sheet; the iPhone keeps the medium detent. Rejected: `modal_style: form_sheet` in the path configuration, which would change the iPhone's sheet too, and a second path configuration rule for iPad, which the path configuration can't tell apart.
- **Pushed pages keep the top Tab Bar on iPad.** On iPhone a pushed page hides the bottom Tab Bar (`hidesBottomBarWhenPushed`, TB-6); the iPad's top Tab Bar ignores that flag and stays, as in Apple's own iPad apps. Decided by the Main Operator's Orchestrator after QA, no code. So a tap on the selected tab can come over a pushed page: it pops to the tab's root (`shouldSelectTab`, TB-4), UIKit's behaviour for a re-tap, which the iPhone never needed.

Not taken from the Depot: its Status tab and Menü-Sheet (ADR 0010 here: no fixed last tab), and its dot that replaces a badge on the top Tab Bar (ADR 0008 there). No CC tab carries a badge (TB-14), so there is nothing to replace. If a tab gets a badge later, the top bar draws none and needs the dot.

The Needs-you Card stays on one device (ADR 0008): the app already reports `model` from the hardware identifier, so an iPad-native build is still "iPad" to the Command Center.
