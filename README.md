# CC-iOS: the Command Center Companion App

The Main Operator's iPhone and iPad companion app for the Command Center (`cc.grekko.de`): the whole web UI through Hotwire Native, App Pushes for system alerts, and the Needs-you Card Live Activity (Lock Screen and Apple Watch). Built for single-operator internal TestFlight use alongside a separate Command Center Rails server.

- Domain language: `GLOSSARY.md`
- Architecture decisions: `docs/adr/`
- Specification and server contract: `docs/spec/`
- Security policy: `SECURITY.md`
- Licence: MIT (`LICENSE`)

## Building and Testing Locally

You do not need access to `cc.grekko.de` to run the tests or try the app in the iOS Simulator:

- **CompanionKit unit tests (macOS, Swift 6.2+):**
  ```bash
  cd Packages/CompanionKit && swift test
  ```
- **Generate the Xcode project and run against the local stub server:**
  ```bash
  xcodegen generate
  bin/stub-server
  ```
  Then point a Debug simulator build at the printed port (`xcrun simctl spawn <udid> defaults write de.grekko.cc-ios baseURL http://localhost:<port>`). See `docs/simulator-checks.md` for details.

Stage: TestFlight
