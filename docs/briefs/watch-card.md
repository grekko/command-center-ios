Command Center iOS: show the Needs-you Card well on the Apple Watch

## Goal

The Needs-you Card (the app's Live Activity) gets a layout made for the Apple Watch Smart Stack: the count headline ("2 need you" / "1 needs you") plus the top entry's title. Without this, watchOS falls back to the Card's compact Dynamic Island view, which shows only the count. Why: the Main Operator wants to see what needs them from the watch, without taking out the iPhone. They agreed on 2026-11-07 in the Orchestrator's chat: watch layout only, no Watch app.

## Scope

- Inside the existing `NeedsYouCard` Widget Extension only. No watchOS app target, no new App ID, no server change, no new contract fields: use the content state that exists (`count`, `top_title`, `top_body`, `top_path`).
- Likely (from the Orchestrator's knowledge, not checked; check Apple's docs first): since watchOS 11 / iOS 18, iPhone Live Activities appear in the paired watch's Smart Stack automatically; `.supplementalActivityFamilies([.small])` on the `ActivityConfiguration` plus `@Environment(\.activityFamily)` gives a custom `.small` layout; a tap on the watch offers to open the app on the iPhone. If any of this is wrong, say so in the Handback, and do only what holds.
- Reuse the approved copy (`card.count` in `docs/spec/README.md`); new strings go into the String Catalog and the spec's copy table, marked as awaiting approval.
- Update the glossary term Needs-you Card (it now also shows on the Apple Watch) and the spec (`docs/spec/needs-you-card.md`, new criteria with prefix `NC`).

## Context

- Repo `~/scm/command-center-ios`, read `AGENTS.md`, `GLOSSARY.md`, `docs/adr/`, `docs/spec/`. The Card's code is in the `NeedsYouCard` target (`project.yml`); its state type `NeedsYouAttributes` is in `Packages/CompanionKit`.
- Build 1.0 (19) is in TestFlight (Stage: TestFlight, `README.md`). After the first TestFlight build this repo works with draft pull requests, not commits to `main`.
- Check the watch layout in the simulator: an iPhone simulator paired with a watch simulator, with a Card started locally (Debug `-startCard YES`; `simctl push` can't update a Live Activity, skill gotcha G-PUSH-1). Attach a screenshot of the watch's Smart Stack to the pull request if you can get one; if pairing in the simulator can't show it, say so and check the SwiftUI preview of the `.small` family instead.

## Gate: TestFlight upload

Don't upload build 20 until the Orchestrator tells you the Main Operator has tried build 19 on their iPhone. Prepare everything up to the upload. When the Orchestrator says go: upload with `bin/testflight` (standing permission for internal TestFlight uploads of this app). If auto mode refuses it, hand back the exact command instead of working around it.

## Done when

A draft pull request with the watch layout, spec and glossary updates, `swift test` green, both targets build, the watch layout checked as described, and (after the go) build 20 `VALID` in the internal group "Main Operator". Write manual checks to start from the installed TestFlight build on the Main Operator's iPhone and watch (what to look at, what to tap), never from checkout or setup.
