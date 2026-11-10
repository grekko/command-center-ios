# Handoff Brief: drop a Needs-you Card the iPhone no longer runs

For: Command Center (`~/scm/grekko.command-center`). From: Command Center iOS, Worker card-not-appearing-5bc8, 2026-11-11.

## Problem

On 2026-11-10 the Needs-you Card disappeared from the Main Operator's iPhone and didn't come back, although Needs you stayed non-empty.

Evidence, from production, read-only:

- `needs_you_cards` row 1: `started_at` 2026-11-10 18:12:58 UTC, `activity_id` `0ECF7865-…`, `updated_at` 18:13:00.
- `~/Library/Logs/command-center.log`:
  - The app posted `/native/live_activities` together with `/native/devices` at launch until 19:13 local.
  - Build 1.0 (85) launched at 23:07, 23:30, 23:45 and 23:56 local. Each launch posted `/native/devices` (204) and no `/native/live_activities`. On launch the app re-observes every running Card and posts its token (spec NC-3), so the iPhone ran no Card.
- `NeedsYouCard.sync` kept sending `updated the Needs-you Card` without errors until at least 22:56 UTC. APNs answered 200 to the update token of a Card the iPhone no longer showed.
- So the row still says a Card runs. No push-to-start goes out until Needs you empties or `LIMIT` (8 h) passes, here about 02:13 UTC on 2026-11-11.

The likely trigger was the update to build 85. The Main Operator swiping the Card away would have the same effect. Either way, the server can't see it: APNs doesn't reject the token right away.

## Contract change (Command Center iOS spec NC-17)

`POST /native/devices` gains `live_activity_ids`: a JSON array of strings.

- It holds the ids of the Needs-you Cards running on that iPhone (`activityState` `.active` or `.stale`). It is `[]` when none run.
- App builds after 1.0 (85) send it on every launch. Older builds don't send the key.

## What the Command Center should do

In `Native::DevicesController#create`, when `params[:live_activity_ids]` is an array (the key is present):

- Let `card = NeedsYouCard.current`.
- If `card.activity_id.present?` and the array doesn't include it, clear the row with a compare-and-set on `activity_id`:

  ```ruby
  NeedsYouCard.where(id: 1, activity_id: card.activity_id).update_all(started_at: nil, activity_id: nil, push_token: nil, digest: nil)
  ```

  Then the next `NeedsYouCard.sync` (hook or reconcile) starts a Card by push-to-start.
- Leave the row alone when `activity_id` is nil, even with `started_at` set: a push-to-start is in flight and the app hasn't registered it yet.
- Leave the row alone when the key is missing (older builds).
- Optional: run a `NeedsYouCard.sync` right away, so the Card returns at launch instead of at the next Needs-you change.
- Optional race guard: skip the reset if the row's `updated_at` is under a minute old. A devices POST built just before a fresh Card showed up in the app could otherwise land after that Card registered, and clear it.

Tests:

- The key is missing: the row is unchanged.
- The id is listed: the row is unchanged.
- The id is not listed (`["other"]`): the row is cleared.
- JSON `"live_activity_ids": []`: the row is cleared. This is the real case, with no Card running. Rails 8.1's deep_munge keeps an empty array, but assert it.
- `activity_id` is nil while `started_at` is set: the row is unchanged.

## Interim (needs the Main Operator's OK, a production write)

Until both sides ship, one reset brings the Card back at the next Needs-you change:

```sh
cd ~/scm/grekko.command-center && RAILS_ENV=production bin/rails runner 'NeedsYouCard.where(id: 1).update_all(started_at: nil, activity_id: nil, push_token: nil, digest: nil)'
```

The device's push-to-start token (row from 2026-11-07, re-posted unchanged by build 85) is still current, so the start should reach the iPhone.
