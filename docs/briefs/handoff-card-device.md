# Handoff Brief: the Needs-you Card on one Card Device, and a restart before iOS's 8 h

For: Command Center (`~/scm/grekko.command-center`). From: Command Center iOS, Worker duplicate-live-activity-0868, 2026-11-18. Agreed with the Main Operator in that Worker's chat; iOS ADR 0008, spec NC-21 to NC-23, GLOSSARY "Card Device".

## Problem

On 2026-11-18 the Main Operator's iPhone showed two Needs-you Cards. Evidence, from production, read-only:

- `devices` holds two rows, both `production` with a push-to-start token: id 1 (created 2026-11-07, the iPhone) and id 2 (created 2026-11-13 19:48 UTC, the iPad).
- `~/Library/Logs/command-center.log`, 2026-11-18T07:12:00Z: `ended the Needs-you Card failed: 410 ExpiredToken`, then `started the Needs-you Card`. Two `/native/live_activities` follow, from two addresses: `17F380E6-…` at 08:12:01 local (iPhone) and `6ED897BD-…` at 08:12:03 (iPad). Each device's `/native/devices` lists only its own Card.
- `NeedsYouCard.sync` sends push-to-start to every device with a token, and `NeedsYouCard.register` keeps whichever Card registers last. Here the iPad's: the iPhone's Card has had no update since.
- The same double start happened on 2026-11-16 15:46Z, 2026-11-17 06:52Z, 15:00Z and 23:11Z.
- The end push at `LIMIT` (8 h) got `410 ExpiredToken` on 2026-11-16, 17 and 18: iOS had already ended the Card at 8 h, and an ended Card stays on the Lock Screen for up to 4 h. With the new one next to it, that's two Cards.

## What the Command Center should do

1. **Card Device** (add the GLOSSARY term; the iOS repo's wording: "The one registered device the Needs-you Card runs on, picked by turning on 'Needs-you Card on this device' in the Command Center's Dashboard Settings from CC on that device. None until picked; while one is picked, turning the switch on is greyed out everywhere else, and any device or browser can turn it off.")
   - `devices` gains `card_device` (boolean, default false, at most one true: a partial unique index) and `model` (string, nullable).
   - `Native::DevicesController#create` stores `params[:model]` when it is `iPhone` or `iPad`. Older app builds don't send it; leave it nil.
   - On deploy, every device has `card_device` false, so the Card stops until the Main Operator picks one. They agreed to this.
2. **Dashboard Settings** (next to the Theme): "Needs-you Card on this device".
   - The viewing device is `Device.find_by(apns_token: cookies[:cc_device])`. The app sets the cookie `cc_device` (lowercase hex APNs token) at every launch.
   - Viewer is a registered device, and no device or this one is the Card Device: an enabled switch.
   - Another device is the Card Device: "On for <model>" ("On for a device" when `model` is nil) with an enabled Turn off, on every other device and in a desktop browser too. Otherwise a reinstalled or restored iPhone, which gets a new `devices` row while the old row stays the Card Device until APNs reports its token gone, could not turn it off anywhere.
   - No Card Device and the viewer isn't a registered device (a desktop browser): the switch greyed out, "Off: turn it on in CC on the device that should show it".
   - Turning it on: only from the registered viewing device, while no device or this one is the Card Device; a compare-and-set that fails when another device took it meanwhile. Accept only a device the cookie names, never one picked in a form field.
   - Turning it off, from any viewer: it clears whichever device is the Card Device at that moment (no compare-and-set for turning off): clears the flag, sends the `end` push to the running Card (as `sync` does) and clears the `needs_you_cards` row.
3. **`NeedsYouCard.sync`** starts by push-to-start only on the Card Device; none means no Card.
4. **`Native::LiveActivitiesController#create`** ignores (204, no register) a Card token whose request's `cc_device` cookie names a device that isn't the Card Device. Once a Card Device exists, it also ignores a Card token without the cookie (an app build before NC-22, such as the iPad with a Card still running from before the deploy), which would otherwise overwrite the Card row as in the bug. Without the cookie, it registers only while no Card Device exists.
5. **Only the Card Device's report drops a Card**: `Native::DevicesController#create` calls `NeedsYouCard.drop_unless_running` only when the device in that request (its `apns_token`) is the Card Device. Otherwise the iPad's launch, which reports `live_activity_ids: []`, would clear the iPhone's Card row without an end push, and the next `sync` would start a second Card next to the one still running. `Native::LiveActivitiesController` takes the environment from the Card Device, not from the device that registered last.
6. **Release a gone Card Device**: when APNs reports the Card Device's token gone (`Device#delivered` destroys it, or a push-to-start answers gone), the flag goes with it, so another device can be picked.
7. **Restart before iOS's limit**: start the new Card before iOS ends the old one at 8 h, so the `end` push still lands and the old Card leaves the Lock Screen at once. For example, `LIMIT = 7.hours + 45.minutes` with reconcile every 5 minutes. Keep the order end, then start.

## Done when

Tests for: model stored; the switch's states; compare-and-set on turning on; turning off ends the Card; turning off from another device or browser; push-to-start only to the Card Device; a foreign `cc_device` Card token ignored; a Card token without `cc_device` ignored once a Card Device exists and registered while none does; a gone token releases the Card Device; the restart before 8 h; a report from a device that isn't the Card Device leaves the Card row alone. Deploy only after the Command Center iOS TestFlight build that sets `cc_device` (spec NC-22) is installed on the iPhone: before it, no device can be picked and the Card stays off. The Handback tells the Command Center iOS Orchestrator, so the Main Operator can run spec NC-23 on the iPhone and iPad.
