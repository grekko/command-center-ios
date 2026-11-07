# Handoff: "＋ Task" from the iOS app starts a Worker twice when its answer gets lost

From Command Center iOS (Worker fix-ios-task-submission-01d2), for the Command Center.

## What happened

On 2026-11-07 the Main Operator submitted "＋ Task" for Project 14 from the iOS app twice with the same Brief. Two Workers started, so one is a duplicate. From the production log (times are Rails "Started"):

- 18:27:22: POST /native/devices, answered 204.
- 18:27:50: POST /projects/14/tasks, answered 303 after 8.9 s (about 18:27:59).
- 18:28:00: POST /native/devices, answered 204.
- 18:28:05: POST /projects/14/tasks with the same Brief, answered 303 after 11.4 s.

**Neither 303 was followed.** A followed redirect logs as `GET /` processed as TURBO_STREAM (the 18:29:48 submit for Project 20 shows one). No such request came after either of these. The second POST came from the same client with no page load in between, so the page still held the Brief with Start enabled.

That is the state Turbo leaves when its fetch fails. In the simulator, against `bin/stub-server` with `TASK_DROP=1` (the Worker starts but the answer never arrives), the result is the same: Start is enabled again, the Brief stays in the field, and the page shows no message. Nothing tells the Main Operator the Worker has already started, so tapping Start again is the obvious next step.

**Why the answer was lost is still open.** Possibilities include a crash or relaunch of the app (the second `/native/devices` registration at 18:28:00 normally comes only from a new app process), the app being in the background during the wait, or the connection dropping on the way through Cloudflare. The iOS side is asking the Main Operator for the phone's crash logs.

The iOS app now shows a native spinner during every form submission (Command Center iOS PR #1, spec SB-12). Hotwire Native drops Turbo's own progress bar. The spinner only gives feedback during the wait. It doesn't prevent a duplicate.

## Asked of the Command Center (your call on how)

1. **Guard duplicates.** A second identical Brief for the same Project within a few minutes should start no second Worker. Answer with a notice naming the one already running. Only this fix stops a duplicate whatever the client did.
2. **Answer fast.** Start the Worker after responding (a job or thread), so the POST returns in well under a second. Today `TasksController#create` runs `Launcher#start_worker` synchronously for 4–11 s, which leaves a long window for the answer to get lost. GET / also took 2–17 s in those minutes.
3. **Say when no answer came.** When `turbo:submit-end` reports no success without a response (a network error; check the detail fields in Turbo 2.0.23), show something like "No answer yet. It may have started; check the Project before trying again." `keep_draft_controller` already listens to that event.
4. **Say it's working.** Add `data-turbo-submits-with="Starting…"` on the Start button and on other slow submits.
5. UX, not the cause here: show the "Started Worker …" notice by the Project card. Today it renders at the top of the layout, off-screen while scrolled to the card.

## Contract

No change to `/native/*` or to the push payloads.
