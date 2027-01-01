# Journey: Open an App Push

Persona: the Main Operator. Screens: the iOS Lock Screen and Notification Centre, then the page of cc.grekko.de the push points to (a managed Session's Session Chat for an API error stop), or, for a Stray Session, its claude.ai Remote Control link in the Claude app.

## Payload (contract, #459)

```json
{
  "aps": {
    "alert": { "title": "Command Center · low disk", "body": "≤ ~200 characters" },
    "sound": "default"
  },
  "path": "/needs_you"
}
```

App Pushes are for system alerts (Command Center ADR 0019, `CompanionApp::AppPush`). Low disk, memory pressure (once more when it turns critical), a failing reconcile step, a Session stopped on an API error or usage limit, and a failed Auto Deploy each push once, when the Needs you entry appears (`ALERT_KINDS`: `low_disk`, `memory_pressure`, `reconcile`, `api_error`, `auto_deploy`). Low disk and memory pressure are per Machine: the title is `<name> · low disk` or `<name> · memory pressure`, with the name `Command Center` for the Core and the Satellite's own for a Satellite (`satellite-1 · low disk`); the low disk body is `<size> available` on the Core and `<size> free` on a Satellite (a Satellite's entry has the key `low_disk:<id>` or `memory_pressure:<id>:…`, and the part before the first colon is its kind, so it pushes like the Core's). A system blocker (`BLOCKERS`: reconcile stuck or not running, which count as one, and a stale Session Snapshot) pushes at once, again every 30 minutes while it lasts, the title "Still: <title>" (the marker first, "Command Center · " dropped, so the banner shows it), and once more when it ends, titled "Cleared: <title>" with the body "Blocked from HH:MM to HH:MM; the Command Center works again". Every other Needs you entry reaches the phone only on the Needs-you Card (`push_key_missing` not even there: `README.md`, "APNs"). No `apns-collapse-id`, no `thread-id`, no grouping. One of `path` or `url`: `path: "/needs_you"` (the Needs you page, since the Command Center's change of 2026-12-23; it was `/`) for low disk, memory pressure, reconcile and all three blocker pushes; for an API error stop of a managed Session, `path: "/sessions/<uuid>/chat"` (its Session Chat, Command Center ADR 0040, since its commit `5e17c3ed` of 2026-11-26); `url` (the claude.ai Remote Control link) only for a Stray Session that has one, `path: "/needs_you"` otherwise; for a failed Auto Deploy, the title `<Project name> · Auto Deploy failed`, the body `<Directory label> at <commit, 7 characters>: <deploy message>` and `path: "/projects/<id>"` (Project Settings, which shows the Directory's last deploy).

## Acceptance criteria

- **AP-1** Given an App Push with `path`, when the Main Operator taps it (app closed, in background or open), then the app shows that page of cc.grekko.de (base URL + `path`), pushed onto the current stack, or as a sheet where the path configuration says so (`path-configuration.md`).
- **AP-2** Given an App Push with `url` (absolute https), when tapped, then the app opens it outside the app (`UIApplication.open`), so a claude.ai link lands in the Claude app; the app itself shows the dashboard.
- **AP-3** Given a `path` that is not relative (doesn't start with `/`, starts with `//`, or contains a scheme), or a `url` that isn't `https`, then the app ignores it and shows the dashboard. A push never loads a foreign site inside the app's web view.
- **AP-4** Given a push with both `path` and `url`, then `path` wins (the page in the app).
- **AP-7** Given the app is open, when an App Push arrives, then it shows as a banner and in the list, with sound.
- **AP-8** Given the app was not running, when an App Push is tapped, then the app launches, and once the first page is ready it opens the push's target (the tap is not lost behind the launch or the Access login; after a login it opens it then).

2026-11-15: AP-5 (a later push with the same `apns-collapse-id` replaces the earlier one) and AP-6 (grouped by Project with `thread-id`) removed: since 2026-11-13 the Command Center pushes only system alerts, each once, without a collapse id or `thread-id` (its commit `195eb82`, ADR 0019). The other ids keep their numbers, because code and tests cite them. Approved by the Main Operator as an Improvement, relayed by the Orchestrator.

2026-12-03: since 2026-11-29 a system blocker pushes more than once (the Command Center's `c52c5eab`, `f4675666`, `fb65dbce`); "Payload" says how. Still no collapse id or `thread-id`, so each push is its own banner and AP-5 and AP-6 stay removed. An Improvement approved by the Main Operator.

2026-12-04: a blocker's repeat push is titled `Still: <title>` and its last `Cleared: <title>` (the Command Center's `3f5ce008`, `f3fae535`, `ff499455`, `8aa8b9b5`; `blocker` when the saved title is blank). The first push keeps its title (`blocker.apns`). An Improvement approved by the Main Operator.

2026-12-11: low disk and memory pressure alerts come per Machine (the Command Center's `c3db7634`, `e1813b7e`); "Payload" says how. New payload `low-disk-satellite.apns`; `low-disk.apns` has the Core's body. An Improvement approved by the Orchestrator.

## Kit tests

Parsing `userInfo` into a target (`.page(path)`, `.external(url)`, `.dashboard`) with every case of `AP-1` to `AP-4`, from the payload files in `docs/spec/payloads/` (`low-disk.apns` for the Core, `low-disk-satellite.apns` for a Satellite, `api-error.apns` for a managed Session's Session Chat, `api-error-stray.apns` for a Stray's `url`, `foreign-path.apns`, and a system blocker's `blocker.apns`, `blocker-still.apns` and `blocker-cleared.apns`), which also feed `xcrun simctl push`.
