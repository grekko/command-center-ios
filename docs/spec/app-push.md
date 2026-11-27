# Journey: Open an App Push

Persona: the Main Operator. Screens: the iOS Lock Screen and Notification Centre, then the page of cc.grekko.de the push points to (a managed Session's Session Chat for an API error stop), or, for a Stray Session, its claude.ai Remote Control link in the Claude app.

## Payload (contract, #459)

```json
{
  "aps": {
    "alert": { "title": "Command Center · low disk", "body": "≤ ~200 characters" },
    "sound": "default"
  },
  "path": "/"
}
```

One App Push per system alert, sent once when its Needs you entry appears: low disk, memory pressure (once more when it turns critical), reconcile failing, and a Session stopped on an API error or usage limit (the server's `AppPush::ALERT_KINDS`: `low_disk`, `memory_pressure`, `reconcile`, `api_error`; Command Center ADR 0019). Every other Needs you entry reaches the phone only on the Needs-you Card. No `apns-collapse-id`, no `thread-id`, no grouping. One of `path` or `url`: `path: "/"` for low disk, memory pressure and reconcile; for an API error stop of a managed Session, `path: "/sessions/<uuid>/chat"` (its Session Chat, Command Center ADR 0040, since its commit `5e17c3ed` of 2026-11-26); `url` (the claude.ai Remote Control link) only for a Stray Session that has one, `path: "/"` otherwise.

## Acceptance criteria

- **AP-1** Given an App Push with `path`, when the Main Operator taps it (app closed, in background or open), then the app shows that page of cc.grekko.de (base URL + `path`), pushed onto the current stack, or as a sheet where the path configuration says so (`path-configuration.md`).
- **AP-2** Given an App Push with `url` (absolute https), when tapped, then the app opens it outside the app (`UIApplication.open`), so a claude.ai link lands in the Claude app; the app itself shows the dashboard.
- **AP-3** Given a `path` that is not relative (doesn't start with `/`, starts with `//`, or contains a scheme), or a `url` that isn't `https`, then the app ignores it and shows the dashboard. A push never loads a foreign site inside the app's web view.
- **AP-4** Given a push with both `path` and `url`, then `path` wins (the page in the app).
- **AP-7** Given the app is open, when an App Push arrives, then it shows as a banner and in the list, with sound.
- **AP-8** Given the app was not running, when an App Push is tapped, then the app launches, and once the first page is ready it opens the push's target (the tap is not lost behind the launch or the Access login; after a login it opens it then).

2026-11-15: AP-5 (a later push with the same `apns-collapse-id` replaces the earlier one) and AP-6 (grouped by Project with `thread-id`) removed: since 2026-11-13 the Command Center pushes only system alerts, each once, without a collapse id or `thread-id` (its commit `195eb82`, ADR 0019). The other ids keep their numbers, because code and tests cite them. Approved by the Main Operator as an Improvement, relayed by the Orchestrator.

## Kit tests

Parsing `userInfo` into a target (`.page(path)`, `.external(url)`, `.dashboard`) with every case of `AP-1` to `AP-4`, from the payload files in `docs/spec/payloads/` (`low-disk.apns`, `api-error.apns` for a managed Session's Session Chat, `api-error-stray.apns` for a Stray's `url`, `foreign-path.apns`), which also feed `xcrun simctl push`.
