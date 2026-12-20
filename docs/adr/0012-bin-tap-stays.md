# `bin/tap` stays next to `bin/mcp.py tap`

Status: accepted 2026-12-20 by the Main Operator (Needs you entry f4js): keep `bin/tap` until the Blueprint's `bin/mcp.py tap` matches part of a name and takes `--nth`. Proposed the same day by a Worker (companion app retrofit).

The blueprint's retrofit check asks to drop `bin/tap`, since `bin/mcp.py tap` taps by name too. The two differ:

- `mcp.py tap '{"label": …}'` matches the whole name only. `bin/tap` matches whole first, then a part, and takes `--nth N` among several.
- `docs/simulator-checks.md` leans on both: about two dozen of its names are a part of the label (`'Photo, ' --nth 1`, `'Go with the recommendation: (a) the app'`, `'Improvement #459'`, `'wants to run a command'`, `'https://github.com/'`) and the photo steps pick tiles with `--nth`. A rewrite to whole names needs every full label read off a running simulator, and the pipeline's `mcp.py` has no `--nth`.

So `bin/tap` and its self-test in `bin/check` stay until the blueprint's `mcp.py tap` takes a part of a name and `--nth` (a Handoff to Claude Knowledge is in the Handback), or the check docs name every element whole. Then `bin/tap` goes, and this ADR with it.
