# Handoff: "＋ Task" gives no feedback while it starts the Worker, so the Main Operator submits twice

From Command Center iOS (Worker fix-ios-task-submission-01d2), for the Command Center.

## What happened

On 2026-11-07 the Main Operator submitted "＋ Task" for Project 14 from the iOS app twice with the same Brief (POST /projects/14/tasks Started 18:27:50 and 18:28:05; 303 after 8.9 s and 11.4 s). Both started a Worker, so one is a duplicate. GET / took 2–17 s in the same minutes.

Both requests reached the server and succeeded. The iOS app follows the 303 and renders the dashboard like Safari does (checked in the simulator against a stub with the same Turbo 2.0.23: morph render, notice shown, keep-draft drops the draft). The real problem is the wait. For 9 s or more the only feedback is the faded Start button. Once it ends, the notice "Started Worker …" renders at the top of the layout, off-screen while the Main Operator is scrolled to the Project card. If they leave the page or the app during the wait, keep-draft restores the Brief on the next load, and Start sends it again.

The iOS app now shows a native spinner during every form submission (Command Center iOS PR, spec SB-12). Hotwire Native drops Turbo's own progress bar. The rest belongs to the Command Center.

## Asked of the Command Center (your call on how)

1. **Answer fast.** Start the Worker after responding (a job or thread), so the POST returns in well under a second. Today TasksController#create runs Launcher#start_worker synchronously.
2. **Show the result where the form is.** Put the notice or the new Worker inside or next to the Project card, or scroll to it, instead of only at the top of the layout.
3. **Say it's working.** Add `data-turbo-submits-with="Starting…"` on the Start button, the same on every slow submit.
4. **Guard duplicates.** A second identical Brief for the same Project within about a minute should start no second Worker. Answer with a notice instead.
5. Optional: find out why GET / takes 2–17 s at times. Slow page loads make every tap in the app feel broken.

## Contract

No change to `/native/*` or to the push payloads.
