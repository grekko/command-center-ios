Command Center: make the served sheet rules match URLs with a query string (Work History search left its sheet)

Why: the Command Center Orchestrator asked (sheets of #486, 2026-11-08) whether a Work History search `/projects/<id>/history?q=…` still opens in the sheet. It does not. Hotwire Native 1.3.1 matches every rule against the path plus `?` plus the query, so the `$` of `^/projects/\d+(/history)?$` rejects it. The search result opens as a page pushed onto the dashboard's stack, and the sheet closes. Command Center iOS Worker `sheet-edge-cases-db25` found this and changed the app's bundled copy. Installed builds load the served rules over the bundled ones, so the fix reaches the TestFlight build only once the Command Center serves it.

## Evidence

- Source, `hotwire-native-ios` 1.3.1:
  - `Source/Turbo/Path Configuration/PathConfiguration.swift:25` has `public var matchQueryStrings = true`.
  - Lines 61-65 match `"\(url.pathPreservingSlash)?\(query)"` when the URL has a query.
  - `PathRule.swift:22-31` counts regex matches anywhere in that string.
  - The app never sets `matchQueryStrings`.
- Simulator (iOS 27.0, Debug build against `bin/stub-server`): open Work History as a sheet, then search "foo". The stub logs `GET /projects/1/history?q=foo`. The results page shows full screen with a "CC" back button, so it was pushed and the sheet was gone.
- With the rules below, the same search stays in the sheet.

## Goal

`Native::PathConfigurationsController::IOS` serves these rules, in this order. Every `$` of a sheet rule becomes `(\?|$)`, and nothing else changes. `^/$` stays: `clear_all` reloads the dashboard at its own URL and would drop a query, and nothing links to `/?…`:

```json
{
  "settings": {},
  "rules": [
    { "patterns": [".*"], "properties": { "context": "default", "pull_to_refresh_enabled": true } },
    { "patterns": ["^/$"], "properties": { "presentation": "clear_all" } },
    { "patterns": ["^/popovers/"], "properties": { "context": "modal", "pull_to_refresh_enabled": false } },
    { "patterns": ["^/popovers/(dashboard-settings|quota|improvement-numbers|summary-.+)(\\?|$)"], "properties": { "modal_style": "medium" } },
    { "patterns": ["^/projects/\\d+(/history)?(\\?|$)"], "properties": { "context": "modal", "pull_to_refresh_enabled": false } },
    { "patterns": ["^/projects/\\d+/tasks/new(\\?|$)"], "properties": { "context": "modal", "modal_style": "medium", "pull_to_refresh_enabled": false } }
  ]
}
```

In the Ruby literal the JSON's `\\?` is written `\\?` too (`"^/projects/\\d+(/history)?(\\?|$)"`): a double-quoted Ruby string needs the backslash escaped, as the existing `\\d` already is.

The app's bundled copy, `App/path-configuration.json` in grekko/command-center-ios, has exactly these rules (draft PR from `worktree-sheet-edge-cases-db25`).

Optional, in the app only: give Work History's search form (`projects/history.html.erb:14`) `data: { turbo_action: "replace" }`. A GET form is an `advance` visit, so each search now pushes another page inside the sheet, with a back button to the previous results. With `replace`, the results replace the page in place. Browsers would then also replace their history entry; leave it out if that matters there.

## Relation to #491

Item 5 of #491 (`docs/briefs/handoff-hotwire-native-alignment.md`) serves the rules again at `ios_v1.json`. Serve these rules there as well. They don't break any installed build, so they need no `ios_v2.json`.

## Done when

- A test asserts the served rules equal the ones above.
- The change is deployed, and the Handback says when.
- Manual check, on the installed TestFlight build, after the deploy:
  1. Quit the app and open it, so it loads the served rules.
  2. Open a Project's Work History (the clock) and search for any word.
  3. The results show in the same sheet.
