# AGENTS.md

This repo builds the iPhone and iPad App CC-iOS (display name "CC"; App Store Connect / TestFlight name "CC - grekko"): the Command Center's Companion App for the Main Operator, bundle `de.grekko.cc-ios`, team `G42DG8HWAK`.

The App follows the `ios-app-pipeline` skill with only these Stages: Specification, Implementation, TestFlight (Audit, Design System, Journeys and Mockups are skipped: it shows the existing web UI). The current Stage is the `Stage:` line in `README.md`.

- Each Stage ends when the user approves its output. Update the `Stage:` line in the same commit as the approval.
- The server side (`/native/*` endpoints, APNs sending) belongs to the Command Center (`~/scm/grekko.command-center`); never edit that repo from here. The contract: `docs/spec/README.md`, "Contract with the Command Center".

## Layout

`docs/spec/` (Specification, push payload files in `docs/spec/payloads/`), `docs/adr/`, `bin/` (helpers: `check`, `deploy`, `asc`, `testflight`, `stub-server`, `mcp.py`, `simulator`), `Packages/CompanionKit`, `App/`, `NeedsYouCard/` (Widget Extension), `Shared/` (code in both targets), `project.yml` (`xcodegen generate`; the `.xcodeproj` is git-ignored).

## Where code goes

- Logic without UIKit, WebKit or ActivityKit goes in `Packages/CompanionKit`, test-first: `cd Packages/CompanionKit && swift test --disable-sandbox --scratch-path ../../build/kit`.
- `App/` is glue only. Debug-only hooks live in `App/Debug/` (files named `Debug*.swift`, excluded from Release) behind `#if DEBUG`; `App/ReleaseHooks.swift` holds their empty Release counterparts.
- Build with `-derivedDataPath build -clonedSourcePackagesDirPath build/SourcePackages`.

## Simulators

- Create, boot and shut down simulators only with `bin/simulator` (skill `ios-app-pipeline`, `reference/devices.md`): `SIMULATOR_RUNTIME=27.3 bin/simulator create "<device>"` (the tap coordinates in `docs/simulator-checks.md` were measured on iOS 27.3; the pin holds per call, so every `create` needs it), `boot <udid>` (returns once booted; exit 75: the Mac-wide cap is reached, wait), `down` before `cc done`. Drive them through `bin/mcp.py`, with a Bash timeout of 600000 ms and no `timeout` wrapper: it caps every answer and the whole run (540 s; split long tool lists across calls), waits for an `agent install` an earlier call left running, and TaskStop or Ctrl-C stops it cleanly (it kills the server and its install). It checks the agent's port before every call and stops on a shared one; when it stops, follow its message (agent won't start: blueprint `reference/devices.md`, "Agent won't start").

## Checking on the simulator

Steps, stub server and tap coordinates: `docs/simulator-checks.md`. Never run `simctl launch --console` or `--console-pty`, even under `timeout`: killing it panicked this Mac's kernel three times, cutting off every Session. Read the app's output with `xcrun simctl spawn <udid> log show`.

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

- Run `bin/check` (tests, Debug and Release builds, no Debug code in Release) before handing back; it must pass. It can run past the Bash tool's 600 s limit: run it with `run_in_background`.
- Workers commit on their worktree branch, no pull request; the Orchestrator reviews and merges it into `main`.
