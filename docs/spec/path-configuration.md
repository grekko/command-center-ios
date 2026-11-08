# Path configuration

The Command Center serves this at `GET /native/path_configuration/ios.json` (#459). Its rules (`Native::PathConfigurationsController` in the Command Center) are the source: the app bundles a copy at `App/path-configuration.json` as fallback (first launch offline, server copy failing) and loads the server copy over it (`Hotwire.loadPathConfiguration(from: [.file(bundled), .server(url)])`). When the server's rules change, mirror them here and in the bundled file, same rules in the same order.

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
    },
    {
      "patterns": ["^/popovers/"],
      "properties": { "context": "modal", "pull_to_refresh_enabled": false }
    }
  ]
}
```

- Every page is pushed onto the stack with pull to refresh (`SB-3`, `SB-10`).
- A link to the dashboard `/` clears the stack back to it rather than pushing a second dashboard. Check in Implementation that dashboard forms redirecting to `/` still morph in place with scroll kept (`SB-4`, Command Center ADR 0009); if `clear_all` breaks that, drop this rule.
- Form redirects back to the same page are replaced in place by Hotwire Native itself (`SB-4`); no rule needed.
- A Popover of the dashboard (a link to `/popovers/<id>`, Command Center commit `3338d79`) opens as a modal sheet in Hotwire's default size (large, no `modal_style`), without pull to refresh, which would fight the sheet's swipe down (`SB-13`). A form in it that redirects to `/` closes the sheet (the `^/$` `clear_all` rule) and the dashboard reloads, but a flash notice is lost: the sheet's web view follows the redirect and uses up the flash, then Hotwire Native 1.3.1 throws that page away and reloads the dashboard. A redirect to Hotwire's `/refresh_historical_location` instead (it needs no rule) closes the sheet and reloads the dashboard with the notice kept (checked against `bin/stub-server`).
