Command Center: open ＋ Task, Project Settings and Work History as native sheets in the Companion App

Why: the Main Operator wants the Companion App to use native sheets wherever a view benefits, keeping the browser version as it is. They approved this list on 2026-11-08 in the Command Center iOS Worker `adopt-native-sheets-for-views-fc69` ("do all of your proposals"). Popovers already open as sheets (your commit `3338d79`); this extends the same mechanism.

## Goal

The path configuration (`Native::PathConfigurationsController::IOS`) serves the rules below, and the pages they point to work inside a sheet. Browsers see no change: every item either needs only a rule (rules affect only the app) or switches markup on `hotwire_native_app?`, as `dashboard/_info` does.

## Contract (with Command Center iOS)

Serve exactly these rules, in this order (the app bundles the same copy as its offline fallback, `App/path-configuration.json`; Hotwire Native merges every matching rule, later ones winning):

```json
{
  "settings": {},
  "rules": [
    { "patterns": [".*"], "properties": { "context": "default", "pull_to_refresh_enabled": true } },
    { "patterns": ["^/$"], "properties": { "presentation": "clear_all" } },
    { "patterns": ["^/popovers/"], "properties": { "context": "modal", "pull_to_refresh_enabled": false } },
    { "patterns": ["^/popovers/(dashboard-settings|quota|improvement-numbers|summary-.+)$"], "properties": { "modal_style": "medium" } },
    { "patterns": ["^/projects/\\d+(/history)?$"], "properties": { "context": "modal", "pull_to_refresh_enabled": false } },
    { "patterns": ["^/projects/\\d+/tasks/new$"], "properties": { "context": "modal", "modal_style": "medium", "pull_to_refresh_enabled": false } }
  ]
}
```

1. **＋ Task as a sheet** (iOS spec `SB-16`). New `GET /projects/:project_id/tasks/new`: the ＋ Task form alone (Brief, `dashboard/_worker_target`, Start), posting to the existing `project_tasks_path`. On the dashboard, in the app only, ＋ Task's `<details>` becomes a link to it (`data-turbo-prefetch="false"`, like a Popover's link); browsers keep the `<details>`. `tasks#create` keeps redirecting to `/`: in the app that closes the sheet. Keep the notice and the alert across that redirect the way `DashboardController#show` already does for `/popovers/` (extend its `flash.keep` referer check to `/tasks/new`). The alert must still land on the card (`flash[:project]`), and `keep-draft` must keep the Brief after a failed start (its key is the form's action + field name, the same as the inline form).
2. **Short Popovers at half height** (`SB-14`). Rule only. The Popover ids `dashboard-settings`, `quota`, `improvement-numbers`, `summary-<session id>` must stay as they are; rename one only together with this rule.
3. **Project Settings and Work History as sheets** (`SB-15`). Rule only, plus, in the app only, hide the "‹ CC" back link on `projects/show` and `projects/history` (a swipe down closes the sheet; the link still works if left, since `/` closes it too). Their forms redirect back to the same page (Orchestrator Start/Restart/Stop via `redirect_back_or_to`), so they stay in the sheet: check that's true for every form on both pages.
4. **A Proposal's App Push opens its Popover** (`AP-9`). `AppPush.deliver_proposals` sends `path: "/popovers/#{dom_id(proposal, :popover)}"` (the id the dashboard's Proposal or Lesson popover uses) instead of `/`. The app then shows the dashboard with that Proposal's sheet over it. A Proposal decided before the tap shows an empty sheet; better: `DashboardController#popover` redirects to `/` when no popover with that id rendered, if that's cheap.

Not asked for (the Main Operator approved skipping them): Project Candidates as a sheet, blocking swipe-to-close in sheets with a text field.

## Context

- iOS side: branch `worktree-adopt-native-sheets-for-views-fc69` of `grekko/command-center-ios` mirrors these rules (`App/path-configuration.json`, `docs/spec/path-configuration.md`, Kit tests, `bin/stub-server`). Change the contract only together with that Project's Orchestrator.
- Existing: `app/views/dashboard/_info.html.erb` (the Popover pattern), `DashboardController#popover` and its `flash.keep`, `app/views/dashboard/show.html.erb` (＋ Task `<details>`), `app/views/projects/show.html.erb`, `history.html.erb`, `app/models/app_push.rb`.

## Done when

A draft pull request with the rules, the ＋ Task page, the app-only markup, the push path, tests (the served rules equal the JSON above; `GET …/tasks/new`; ＋ Task is a link with the Hotwire Native user agent and a `<details>` without; the flash survives `tasks#create` from the sheet; the Proposal push's path), and a Handback naming any contract change.
