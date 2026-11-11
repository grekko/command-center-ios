# Glossary

Terms of the Command Center iOS app. Terms of the Command Center itself (Main Operator, Session, Worker, Orchestrator, Handback, Proposal, Lesson, Needs you) are defined in the Command Center's `GLOSSARY.md` and mean the same here.

**Companion App**:
The Main Operator's iPhone app for the Command Center: the whole web UI, plus App Pushes and the Needs-you Card. Used by the Main Operator alone, installed through TestFlight.
_Avoid_: iOS client, wrapper

**App Push**:
A notification the Command Center sends to the Companion App: one per Needs you entry, and one quiet one (no sound) per new Proposal, which does not count toward the Needs-you Card. A later change to the same entry replaces it rather than adding another. App Pushes are grouped by Project.
_Avoid_: Push (the retired Pushover notification), alert

**Needs-you Card**:
The Companion App's Live Activity on the Lock Screen, also shown in the paired Apple Watch's Smart Stack: how many Needs you entries are open and the top one. Tapping it opens that entry (on the watch: offers to open it on the iPhone).
_Avoid_: widget, Live Activity (the iOS mechanism, not the concept)

**Push Action**:
A button on an App Push that acts without opening the app. A Proposal's App Push has two: Approve (first, so the Apple Watch's double-tap approves; ADR 0005) and Dismiss.
_Avoid_: quick action

**Card Action**:
A button on the Needs-you Card that acts without opening the app. One so far: Approve, shown only when the Command Center marks the top entry approvable: a Command Request (the Command Center's term), which it approves, or a waiting Session's permission prompt, which it answers with "Yes" (ADR 0006). Also on the Apple Watch's Smart Stack (since 2026-11-11).
_Avoid_: Push Action (that is on an App Push), quick action

**App Lock**:
The cover the Companion App puts over itself while in the background, and keeps up after five minutes away until Face ID or the passcode unlocks it.
_Avoid_: lock screen (the iPhone's own), passcode screen

**Theme Icon**:
The Companion App's Home Screen icon in the colours of the Theme (the Command Center's term) picked in Dashboard Settings: one per Theme, the blue one for Default.
_Avoid_: alternate icon (the iOS mechanism, not the concept), app theme

**Home Screen Action**:
One of the two entries a long press on the Companion App's icon offers: "Needs you" (the dashboard) and "＋ Task" (the last Project's ＋ Task).
_Avoid_: quick action (ambiguous with Push Action), shortcut
