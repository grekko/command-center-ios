# Journey: Open an App Push

Persona: the Main Operator. Screens: the iOS Lock Screen and Notification Centre, then the page of cc.grekko.de the push points to, or the claude.ai Remote Control link in the Claude app.

## Payload (contract, #459)

```json
{
  "aps": {
    "alert": { "title": "Command Center iOS · waits for you", "body": "≤ ~200 characters" },
    "thread-id": "command-center-ios",
    "category": "PROPOSAL"
  },
  "path": "/projects/12",
  "url": "https://claude.ai/code/session_…",
  "proposal_id": 459
}
```

`apns-collapse-id` (header) replaces an earlier push of the same entry; `thread-id` groups by Project; `category` only on Proposals; one of `path` or `url`; `proposal_id` only on Proposals.

## Acceptance criteria

- **AP-1** Given an App Push with `path`, when the Main Operator taps it (app closed, in background or open), then the app shows that page of cc.grekko.de (base URL + `path`), pushed onto the current stack, or as a sheet where the path configuration says so (`AP-9`, `path-configuration.md`).
- **AP-2** Given an App Push with `url` (absolute https), when tapped, then the app opens it outside the app (`UIApplication.open`), so a claude.ai link lands in the Claude app; the app itself shows the dashboard.
- **AP-3** Given a `path` that is not relative (doesn't start with `/`, starts with `//`, or contains a scheme), or a `url` that isn't `https`, then the app ignores it and shows the dashboard. A push never loads a foreign site inside the app's web view.
- **AP-4** Given a push with both `path` and `url`, then `path` wins (the page in the app).
- **AP-5** Given two pushes with the same `apns-collapse-id`, then Notification Centre shows only the later one (iOS behaviour; checked with `xcrun simctl push` on the simulator, against #459 live).
- **AP-6** Given pushes of two Projects, then Notification Centre groups them by Project (`thread-id`).
- **AP-7** Given the app is open, when an App Push arrives, then it shows as a banner and in the list, with sound.
- **AP-8** Given the app was not running, when an App Push is tapped, then the app launches, and once the first page is ready it opens the push's target (the tap is not lost behind the launch or the Access login; after a login it opens it then).
- **AP-9** Given a Proposal's App Push (its `path` is that Proposal's Popover, `/popovers/<id>`), when tapped, then the app shows the dashboard with the Proposal's sheet over it (`SB-13`), Approve and Dismiss right there. Tapped after the Proposal was decided, the sheet says the Proposal was already approved or dismissed (the Command Center's page for a gone Popover, #492); a swipe down closes it. Should a sheet's first load redirect out of the sheet instead, the sheet closes (`SB-19`).

## Kit tests

Parsing `userInfo` into a target (`.page(path)`, `.external(url)`, `.dashboard`) with every case of `AP-1` to `AP-4`, from the payload files in `docs/spec/payloads/`, which also feed `xcrun simctl push`.
