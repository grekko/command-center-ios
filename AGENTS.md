# AGENTS.md

This repo builds the iPhone App CC-iOS (display name "CC"): the Command Center's Companion App for the Main Operator, bundle `de.grekko.cc-ios`, team `G42DG8HWAK`.

The App follows the `ios-app-pipeline` skill with only these Stages: Specification, Implementation, TestFlight (Audit, Design System, Journeys and Mockups are skipped: it shows the existing web UI). The current Stage is the `Stage:` line in `README.md`.

- Each Stage ends when the user approves its output. Update the `Stage:` line in the same commit as the approval.
- The server side (`/native/*` endpoints, APNs sending) belongs to the Command Center (`~/scm/grekko.command-center`); never edit that repo from here. The contract: `docs/briefs/handoff-command-center-app-pushes.md`.

## Layout

`docs/spec/` (Specification, push payload files in `docs/spec/payloads/`), `docs/adr/`, `docs/briefs/`, `bin/` (helpers: `check`, `asc`, `testflight`, `stub-server`, `mcp.py`), `Packages/CompanionKit`, `App/`, `NeedsYouCard/` (Widget Extension), `Shared/` (code in both targets), `project.yml` (`xcodegen generate`; the `.xcodeproj` is git-ignored).

## Where code goes

- Logic without UIKit, WebKit or ActivityKit goes in `Packages/CompanionKit`, test-first: `cd Packages/CompanionKit && swift test --scratch-path ../../build/kit`.
- `App/` is glue only. Debug-only hooks live in `App/Debug/` (files named `Debug*.swift`, excluded from Release) behind `#if DEBUG`; `App/ReleaseHooks.swift` holds their empty Release counterparts.
- Build with `-derivedDataPath build -clonedSourcePackagesDirPath build/SourcePackages`.

## Checking on the simulator

1. Simulator: iOS 26.5 with "iPhone 17": `xcrun simctl create "<name> iPhone 17" com.apple.CoreSimulator.SimDeviceType.iPhone-17 com.apple.CoreSimulator.SimRuntime.iOS-26-5`. iOS 27.0 only once its runtime is reinstalled in Xcode Settings: `simctl list runtimes` lists it, but `simctl create` fails with "runtime path not found". Not iOS 27.1: it has only "iPhone Duo" ("iPhone 17" fails with "Incompatible device"), and its screenshots are black. Build and install: `xcodegen generate && xcodebuild -scheme CCiOS -destination 'id=<udid>' -derivedDataPath build -clonedSourcePackagesDirPath build/SourcePackages build && xcrun simctl install <udid> build/Build/Products/Debug-iphonesimulator/CCiOS.app`.
2. `bin/stub-server` (plays cc.grekko.de and Cloudflare Access on localhost). It picks a free port and prints it in its first line, so parallel Workers don't collide; `bin/stub-server <port>` fixes one. Start it as a background task and stop it with TaskStop, or `kill $(lsof -iTCP:<port> -sTCP:LISTEN -t)`; never `pkill -f bin/stub-server`, it kills other Workers' stubs.
3. Point Debug builds at it: `xcrun simctl spawn <udid> defaults write de.grekko.cc-ios baseURL http://localhost:<port>` (a launch argument is lost when a notification launches the app).
4. Sign in on the stub with any PIN. The first signed-in page asks for notification permission; wait until `mobile_list_elements_on_screen` lists the alert, then tap "Allow" (on an iPhone 17: `bin/mcp.py mobile_click_on_screen_at_coordinates '{"x":275,"y":518}'`), or the tap hits whatever is behind it. `simctl privacy … grant` can't do it: notifications is no TCC service ("Failed to create TCC authorization record").
5. Open a page or sheet without tapping: `xcrun simctl openurl <udid> 'cc-ios://open?path=/projects/1/history'`. The first such link asks "Open in “CC”?"; tap "Open" (iPhone 17: x 275, y 475).
6. Pushes: `xcrun simctl push <udid> de.grekko.cc-ios docs/spec/payloads/<name>.apns`. Live Activity updates can't be sent this way; they need APNs.
7. Taps: `MCP_DEVICE=<udid> python3 bin/mcp.py <tool> '<json>'` (mobile-mcp; Bash sandbox off; `mkdir -p tmp` before saving screenshots there). A local Card: launch with `-startCard YES`. The first Card asks "Allow Live Activities from CC?" on the Lock Screen (lock and wake: `mobile_press_button '{"button":"LOCK"}'` twice); tap "Allow" (iPhone 17: x 290, y 623).
8. Logs: `xcrun simctl spawn <udid> log show --info --predicate 'subsystem == "de.grekko.cc-ios"'`. The simulator drops debug-level logs until `xcrun simctl spawn <udid> log config --subsystem de.grekko.cc-ios --mode "level:debug,persist:debug"`; then add `--debug`. Never `simctl launch --console`.
9. Watch: mobile-mcp can't drive watchOS simulators ("Device … not found"); check a watch view with an `ImageRenderer` render of the `.small` view, or by hand on the device.

## Ground rules

Coding agents write all code here. The glossary and the ADRs are how a human steers.

### Domain language: `GLOSSARY.md`

- Read it before naming anything. Terms of the Command Center itself mean what its own `GLOSSARY.md` says.
- Add a new term in the same change that introduces the concept. Keep the glossary to definitions only.

### Decisions: `docs/adr/`

- Read the ADRs that touch the area you are changing.
- Write a new ADR when a decision is hard to reverse, surprising without context, and the result of a real trade-off. Name it `NNNN-slug.md`, one past the highest number.
- Changing what an ADR decides, or what a glossary term means, needs the user's approval.

### Git

- Run `bin/check` (tests, Debug and Release builds, no Debug code in Release) before `cc push-branch` or opening a pull request; it must pass.
- Until the first TestFlight build, Workers commit on their worktree branch and push it with `cc push-branch`; the Orchestrator merges it into `main`.
- From then on, every change goes through a pull request.
