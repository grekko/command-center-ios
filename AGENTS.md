# AGENTS.md

This repo builds the iPhone App CC-iOS (display name "CC"): the Command Center's Companion App for the Main Operator, bundle `de.grekko.cc-ios`, team `G42DG8HWAK`.

The App follows the `ios-app-pipeline` skill with only these Stages: Specification, Implementation, TestFlight (Audit, Design System, Journeys and Mockups are skipped: it shows the existing web UI). The current Stage is the `Stage:` line in `README.md`.

- Each Stage ends when the user approves its output. Update the `Stage:` line in the same commit as the approval.
- The server side (`/native/*` endpoints, APNs sending) belongs to the Command Center (`~/scm/grekko.command-center`); never edit that repo from here. The contract: `docs/briefs/handoff-command-center-app-pushes.md`.

## Layout

`docs/spec/` (Specification, push payload files in `docs/spec/payloads/`), `docs/adr/`, `docs/briefs/`, `bin/` (helpers: `asc`, `testflight`, `stub-server`, `mcp.py`), `Packages/CompanionKit`, `App/`, `NeedsYouCard/` (Widget Extension), `Shared/` (code in both targets), `project.yml` (`xcodegen generate`; the `.xcodeproj` is git-ignored).

## Where code goes

- Logic without UIKit, WebKit or ActivityKit goes in `Packages/CompanionKit`, test-first: `cd Packages/CompanionKit && swift test --scratch-path ../../build/kit`.
- `App/` is glue only. Debug-only hooks live in `App/Debug/` (files named `Debug*.swift`, excluded from Release) behind `#if DEBUG`; `App/ReleaseHooks.swift` holds their empty Release counterparts.
- Build with `-derivedDataPath build -clonedSourcePackagesDirPath build/SourcePackages`.

## Checking on the simulator

1. `bin/stub-server` (plays cc.grekko.de and Cloudflare Access on localhost:4567).
2. Point Debug builds at it: `xcrun simctl spawn <udid> defaults write de.grekko.cc-ios baseURL http://localhost:4567` (a launch argument is lost when a notification launches the app).
3. Pushes: `xcrun simctl push <udid> de.grekko.cc-ios docs/spec/payloads/<name>.apns`. Live Activity updates can't be sent this way; they need APNs.
4. Taps: `MCP_DEVICE=<udid> python3 bin/mcp.py <tool> '<json>'` (mobile-mcp). A local Card: launch with `-startCard YES`.
5. Logs: `xcrun simctl spawn <udid> log show --info --predicate 'subsystem == "de.grekko.cc-ios"'`. Never `simctl launch --console`.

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

- Until the first TestFlight build, Workers commit on their worktree branch and push it with `cc push-branch`; the Orchestrator merges it into `main`.
- From then on, every change goes through a pull request.
