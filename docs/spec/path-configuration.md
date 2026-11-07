# Path configuration

The Command Center serves this at `GET /native/path_configuration/ios.json` (#459). The app bundles the same file as fallback and loads the server copy over it (`Hotwire.loadPathConfiguration(from: [.file(bundled), .server(url)])`). The Orchestrator passes it to #459; the bundled copy lives in the app at `App/path-configuration.json`.

```json
{
  "settings": {},
  "rules": [
    {
      "patterns": [".*"],
      "properties": { "context": "default", "pull_to_refresh_enabled": true }
    },
    {
      "patterns": ["^/$"],
      "properties": { "presentation": "clear_all" }
    }
  ]
}
```

- Every page is pushed onto the stack with pull to refresh (`SB-3`, `SB-10`).
- A link to the dashboard `/` clears the stack back to it rather than pushing a second dashboard. Check in Implementation that dashboard forms redirecting to `/` still morph in place with scroll kept (`SB-4`, Command Center ADR 0009); if `clear_all` breaks that, drop this rule.
- Form redirects back to the same page are replaced in place by Hotwire Native itself (`SB-4`); no rule needed.
- No modal rules in v1: the web UI has no forms meant as sheets.
