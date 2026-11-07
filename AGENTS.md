# AGENTS.md

This repo builds the iPhone App CC-iOS (display name "CC"): the Command Center's Companion App for the Main Operator, bundle `de.grekko.cc-ios`, team `G42DG8HWAK`.

The App follows the `ios-app-pipeline` skill with only these Stages: Specification, Implementation, TestFlight (Audit, Design System, Journeys and Mockups are skipped: it shows the existing web UI). The current Stage is the `Stage:` line in `README.md`.

- Each Stage ends when the user approves its output. Update the `Stage:` line in the same commit as the approval.
- The server side (`/native/*` endpoints, APNs sending) belongs to the Command Center (`~/scm/grekko.command-center`); never edit that repo from here. The contract: `docs/briefs/handoff-command-center-app-pushes.md`.

## Layout

`docs/spec/` (Specification), `docs/adr/`, `docs/briefs/`, `bin/` (helpers). From Implementation: `Packages/CompanionKit` (pure Swift, `swift test`), `App/`, `NeedsYouCard/` (Widget Extension), `project.yml`.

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
