# Glossary

Terms of the Command Center iOS app. Terms of the Command Center itself (Main Operator, Session, Worker, Orchestrator, Handback, Proposal, Lesson, Needs you, Needs you entry, App Push, Change Request, the Change Requests view, Command Approval Request, Session Chat, Screen View, Composer, Send Queue, Bridge Component, Backlog page, Work Item, Proposal Page, Proposal Link, Discussion Worker, Startup Prompt) are defined in the Command Center's `GLOSSARY.md` and mean the same here.

**Companion App**:
The Main Operator's iPhone and iPad app for the Command Center: the whole web UI, plus App Pushes for system alerts and the Needs-you Card. Used by the Main Operator alone, installed through TestFlight.
_Avoid_: iOS client, wrapper

**Slash Command List**:
The list of a Session's skills and Claude Code commands above the Composer's bar while its text is `/` and part of a name; the Project's own skills come first, marked "This Project", then user-level skills, then Claude Code's commands; a tap fills in `/name `. The web Session Chat has the same list; the Composer shows it from the `commands` its `connect` message carries.
_Avoid_: command palette, autocomplete

**Needs-you Card**:
The Companion App's Live Activity on the Lock Screen, also shown in the paired Apple Watch's Smart Stack: how many Needs you entries are open and the top one. Tapping it opens the Needs you tab (on the watch: offers to open it on the iPhone).
_Avoid_: widget, Live Activity (the iOS mechanism, not the concept)

**Card Device**:
The one registered device the Needs-you Card runs on, picked by turning on "Needs-you Card on this device" in the Command Center's Dashboard Settings from CC on that device. None until picked; while one is picked, turning the switch on is greyed out everywhere else, and any device or browser can turn it off.
_Avoid_: primary device, main iPhone

**Card Action**:
A button on the Needs-you Card that acts without opening the app. One so far: Approve, shown only when the Command Center marks the top entry approvable: a Command Approval Request (the Command Center's term), which it approves, or a waiting Session's permission prompt, which it answers with "Yes" (ADR 0006). Also on the Apple Watch's Smart Stack (since 2026-11-11).
_Avoid_: quick action

**App Lock**:
The cover the Companion App puts over itself while in the background, and keeps up after five minutes away until Face ID or the passcode unlocks it.
_Avoid_: lock screen (the iPhone's own), passcode screen

**Theme Icon**:
The Companion App's Home Screen icon in the colours of the Theme (the Command Center's term) picked in Dashboard Settings: one per Theme, the blue one for Default.
_Avoid_: alternate icon (the iOS mechanism, not the concept), app theme

**Home Screen Action**:
One of the two entries a long press on the Companion App's icon offers: "Needs you" (the Needs you tab, approved by the Main Operator on 2026-12-16) and "＋ Change Request" (the last Project's ＋ Change Request).
_Avoid_: quick action (ambiguous with Card Action), shortcut

**Tab Bar**:
The Companion App's bar, at the bottom on iPhone and at the top on iPad (ADR 0011; no sidebar), one tab per link of the Top Navigation, today five, left to right: Epics (`/epics`), Needs you (the Command Center's Needs you page, `/needs_you`; the tab the app opens on, wherever the web lists it), Projects (the dashboard), Chats (every live Session Chat) and Settings (what Dashboard Settings holds; its Consumption link opens the Consumption page inside it). Each tab keeps its own stack of pages; a link to another tab's root page switches to that tab.
_Avoid_: menu, navigation bar (the bar at the top), sidebar

**Top Navigation**:
The Command Center's `nav.main`, whose direct links are the Companion App's tabs: title and page, in order. Hidden in the app, which draws the Tab Bar from it.
_Avoid_: navigation bar (the app's bar at the top), menu

**Low Quota Label**:
The amber "Low quota" capsule in every page's navigation bar while the Command Center's Low Quota Mode (its term) is on: leading, beside the Back button, on iPhone; trailing, inside the Jump Menu button, on iPad. Not interactive; the words are the signal, the colour is extra. Follows the latest fresh page render of any tab; off until a page says otherwise.
_Avoid_: badge (the web dashboard's `#low-quota-badge`), status bar item (the system status bar can't carry app content)

**Jump Menu**:
The native menu at the top right of the dashboard in the Projects tab and of the Chats page in the Chats tab (Bridge Component `jump-menu`). On the dashboard it lists every Project card, and a tap scrolls to that card; on Chats it lists every Project whose Orchestrator runs, and a tap opens that Orchestrator's Session Chat.
_Avoid_: shortcut menu, project picker
