# Path configuration

The Command Center serves this at `GET /native/path_configuration/ios_v1.json` (Handoff #491; `ios.json` of #459 before). The `_v1` lets a later app version ask for rules the installed one doesn't understand under a new name. Hotwire caches the server copy by file name, so a cached `ios.json` from an older build is ignored; while `ios_v1.json` 404s, the bundled copy applies. Its rules (`Native::PathConfigurationsController` in the Command Center) are the source: the app bundles a copy at `App/path-configuration.json` as fallback (first launch offline, server copy failing) and loads the server copy over it (`Hotwire.loadPathConfiguration(from: [.file(bundled), .server(url)])`). When the server's rules change, mirror them here and in the bundled file, same rules in the same order.

```json
{
  "settings": {},
  "rules": [
    {
      "patterns": [".*"],
      "properties": { "context": "default", "pull_to_refresh_enabled": true }
    },
    {
      "patterns": ["^/sessions/[^/]+/chat(\\?|$)"],
      "properties": { "pull_to_refresh_enabled": false }
    },
    {
      "patterns": ["^/$"],
      "properties": { "presentation": "clear_all" }
    },
    {
      "patterns": ["^/consumption(\\?|$)"],
      "properties": { "query_string_presentation": "replace" }
    },
    {
      "patterns": ["^/popovers/"],
      "properties": { "context": "modal", "pull_to_refresh_enabled": false }
    },
    {
      "patterns": ["^/projects/\\d+(/history)?(\\?|$)"],
      "properties": { "context": "modal", "pull_to_refresh_enabled": false }
    },
    {
      "patterns": ["^/projects/\\d+/tasks/new(\\?|$)"],
      "properties": { "context": "modal", "modal_style": "medium", "pull_to_refresh_enabled": false }
    }
  ]
}
```

- Hotwire Native 1.3.1 matches each rule against the path plus `?` and the query (`matchQueryStrings`, on by default), so every sheet rule anchored at its end with `$` ends in `(\?|$)` instead (`^/$` stays: `clear_all` reloads the dashboard at its own URL, which would drop a query): `^/projects/1/history$` missed a search, `/projects/1/history?q=…`, which then left the sheet (`SB-20`).
- The Consumption page (`/consumption`, opened in Settings or from a link, no tab of its own since 2026-12-28) switches its range and grouping with query links to itself: `query_string_presentation: replace` (Hotwire Native's own setting) replaces the page for a link to the same path with another query, instead of stacking one page per tap. Only Consumption has it: a Popover is `<same path>?popover=<id>` and is pushed (`SB-32`, `SB-35`). Pending in the Command Center's copy (Handoff), which replaces the bundled one.
- Every page is pushed onto the stack with pull to refresh (`SB-3`, `SB-10`).
- A link to the dashboard `/` clears the stack back to it rather than pushing a second dashboard. Check in Implementation that dashboard forms redirecting to `/` still morph in place with scroll kept (`SB-4`, Command Center ADR 0009); if `clear_all` breaks that, drop this rule.
- Form redirects back to the same page are replaced in place by Hotwire Native itself (`SB-4`); no rule needed.
- A Popover of the dashboard (a link to `/popovers/<id>`, Command Center commit `3338d79`) opens as a modal sheet in Hotwire's default size (large, no `modal_style`), without pull to refresh, which would fight the sheet's swipe down (`SB-13`). A form in it that redirects to `/` closes the sheet (the `^/$` `clear_all` rule) and the dashboard reloads, but a flash notice is lost: the sheet's web view follows the redirect and uses up the flash, then Hotwire Native 1.3.1 throws that page away and reloads the dashboard. A redirect to Hotwire's `/refresh_historical_location` instead (it needs no rule) closes the sheet and reloads the dashboard with the notice kept (checked against `bin/stub-server`).
- Project Settings (`/projects/<id>`) and its Change Requests view (`/projects/<id>/history`) open as a large sheet over the dashboard (`SB-15`). Their forms redirect back to the same page, so they stay in the sheet; a link to `/` closes it.
- The Session Chat (`/sessions/<uuid>/chat`, Command Center ADR 0040) is pushed on the main stack (`SB-29`). It has no pull to refresh (the Command Center's rule of 2026-11-27, its comment in the Command Center's `app/controllers/native/path_configurations_controller.rb`): an overscroll at its top would reload it, and a swipe down there pulls the Composer's keyboard away (`NV-12`). The rule only sets `pull_to_refresh_enabled`, so it sits right after `.*`, as on the server.
- A Popover off the dashboard is a pushed page (`SB-28`, `SB-32`, `SB-33`; Command Center 5cdd0b0c, c934e1a1): `/projects/<id>/history?popover=<id>` matches the `/history` sheet rule, so it is pushed inside the Change Requests sheet; `/projects/<id>/backlog?popover=<id>` and `/proposals/<id>?from=<Session ID>` match only `.*`, so they are pushed on the main stack. A chat's Needs you list, `/sessions/<uuid>/chat?popover=needs-you-list` (`SB-35`), matches `.*` and the chat's rule: pushed on the main stack, without pull to refresh. `PathConfigurationTests` pins these.
- ＋ Change Request (`/projects/<id>/tasks/new`, the Command Center's page for the app; the browser keeps its inline form) opens as a half-height sheet (`SB-16`). Start closes it and the dashboard shows the notice, as a Popover's form does.

