# AGENTS.md

This repo builds the iPhone and iPad App CC-iOS (display name "CC"; App Store Connect / TestFlight name "CC - grekko"): the Command Center's Companion App for the Main Operator, bundle `de.grekko.cc-ios`, team `G42DG8HWAK`.

The App follows the `ios-app-pipeline` skill with only these Stages: Specification, Implementation, TestFlight (Audit, Design System, Journeys and Mockups are skipped: it shows the existing web UI). The current Stage is the `Stage:` line in `README.md`. Built from blueprint `rails-companion-ios`. The iPad layout is the blueprint's `reference/ipad.md`; a deviation goes into an ADR (0011).

- Each Stage ends when the user approves its output. Update the `Stage:` line in the same commit as the approval.
- The server side (`/native/*` endpoints, APNs sending) belongs to the Command Center (`~/scm/grekko.command-center`); never edit that repo from here. The contract: `docs/spec/README.md`, "Contract with the Command Center".

@docs/blueprint-rules.md

## Layout

`docs/spec/` (Specification, push payload files in `docs/spec/payloads/`), `docs/adr/`, `bin/` (helpers: `check`, `deploy`, `asc`, `testflight`, `testflight-wait`, `release-gate`, `md-size`, `git-hooks/`, `stub-server`, `mcp.py`, `simulator`), `Packages/CompanionKit`, `App/`, `NeedsYouCard/` (Widget Extension), `Shared/` (code in both targets), `project.yml` (`xcodegen generate`; the `.xcodeproj` is git-ignored). `bin/git-hooks/` regenerates it after every merge, commit and checkout (setup: the header of `bin/git-hooks/xcodegen`). Without the hooks, run `xcodegen generate` yourself.

## Where code goes

- Logic without UIKit, WebKit or ActivityKit goes in `Packages/CompanionKit`, test-first: `cd Packages/CompanionKit && swift test --disable-sandbox --scratch-path ../../build/kit`.
- `App/` is glue only. Debug-only hooks live in `App/Debug/` (files named `Debug*.swift`, excluded from Release) behind `#if DEBUG`; `App/ReleaseHooks.swift` holds their empty Release counterparts.
- Release builds always use `https://cc.grekko.de`; Debug builds take `xcrun simctl spawn <udid> defaults write de.grekko.cc-ios baseURL http://localhost:<port>` (never a launch argument).
- Build with `-derivedDataPath build -clonedSourcePackagesDirPath build/SourcePackages`.

## Simulators

- Pin the runtime on every `create`: `SIMULATOR_RUNTIME=27.3 bin/simulator create "<device>"` (the tap coordinates in `docs/simulator-checks.md` and its parts were measured on iOS 27.3; the pin holds per call). `.github/workflows/ci.yml` pins Xcode 27.3 in `DEVELOPER_DIR`: bump both together. After `boot`, the agent app is in front: press HOME or launch CC before the first listing.

- Steps, stub server and tap coordinates: `docs/simulator-checks.md` (setup, stub server, tapping; it lists its parts, one file per topic). Read the app's log with `bin/simulator log <udid>`.

## TestFlight

`bin/deploy` (the Blueprint's, through the shim; what this Project's `cc deploy --project` runs, on its own while Auto Deploy is on for the Project; with it off, by hand only, the Orchestrator running it after each merge) uploads a build when app code changed, sets What to Test from the commit subjects since the previous build, and waits until it is in the internal group: write each commit subject that changes app code as a plain sentence a tester understands. By hand: `bin/testflight` from a clean checkout; it runs `bin/release-gate` on the archive and stops before the upload if a check fails. After a manual `bin/testflight` upload only (`bin/deploy` already set What to Test and waited; running `--notes` after it overwrites its notes), write the build's notes to a file (a bullet list, one line per user-visible change since the previous build, in plain words) and run `bin/testflight-wait --build <number> --notes <file> --testers` in the background (`--testers` waits until testers can install the build, not just until Apple has processed it); omit `--attach` for this TestFlight-only app.

## Ground rules

Coding agents write all code here. The glossary and the ADRs are how a human steers.

### Domain language: `GLOSSARY.md`

- Read it before naming anything. Terms of the Command Center itself mean what its own `GLOSSARY.md` says.
- Add a new term in the same change that introduces the concept. Keep the glossary to definitions only.

### Language

- Native strings are in English, like the Command Center's UI, in a String Catalog. Repo docs are English.

### Colour

- The Main Operator has a red/green colour deficiency. In any native UI, show gain/loss and good/bad as cyan/orange (or blue/yellow), never green/red, with a sign, word or icon as the second signal, on a high-contrast background.

### Decisions: `docs/adr/`

- Read the ADRs that touch the area you are changing.
- Write a new ADR when a decision is hard to reverse, surprising without context, and the result of a real trade-off. Name it `NNNN-slug.md`, one past the highest number.
- Changing what an ADR decides, or what a glossary term means, needs the user's approval.

### Secrets

This repository is public. Never commit secrets, signing material, credentials, or private host details (`.p8`, `.p12`, `.cer`, `.mobileprovision`, `.keychain-db`, tokens, passwords, cookies, API keys, `.env` files, LAN IPs/hostnames, or `/Users/<name>` home paths).

- **Where secrets live instead:**
  - App Store Connect API credentials (`ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEYCHAIN_PASSWORD`, `private_keys/AuthKey_<KEY_ID>.p8`, signing keychains) in `~/.appstoreconnect/` or environment variables;
  - APNs signing keys on the Command Center host (`~/.apns/`, outside this repo);
  - Local Debug overrides (`baseURL`, `lockAfter`) via `xcrun simctl spawn <udid> defaults write`, never committed.
- **If a secret slips into a commit:**
  - **Not pushed yet:** undo the commit (`git reset --soft HEAD~1`), remove the secret, re-commit, and verify with `gitleaks git --redact --log-opts="origin/main..HEAD" .`.
  - **Already pushed:** treat it as compromised immediately. Stop and notify the Main Operator to revoke and rotate the secret first; only after rotation, purge it from history (`git filter-repo` + force-push) and request GitHub cache purge if needed.

### Git

- Run `bin/check` (tests, Debug and Release builds, no Debug code in Release) before handing back; it must pass. It can run past the Bash tool's 600 s limit: run it with `run_in_background`.
- Workers commit on their worktree branch, no pull request; the Orchestrator reviews and merges it into `main`.
