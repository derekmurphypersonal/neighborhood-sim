# Handoff

Last updated: 2026-12-17, by Claude (Opus 5.5), at M1-C step 1 (documents brought up to date; no behavior change).

This file says what is in progress and what is next. Settled matters are in [DECISIONS.md](../DECISIONS.md) and [ROADMAP.md](ROADMAP.md) and are not repeated here. Read `DECISIONS.md` first, then this.

## 1. Session goal

M1 is accepted (D-048) and the M1-P polish pass (D-057, D-058, D-059) is finished after eight rounds. Derek has approved working on the next milestone, **M1-C "Neighbors who matter"** (see [ROADMAP.md](ROADMAP.md)): make the one-week game on Fixture Street matter, so relationships change what residents do and the player has a few household choices with real costs. No M2 systems.

In progress:

- **M1-C step 1, documents** (this update): README, `CLAUDE.md`, this file, `ROADMAP.md`, the status lines of the design documents, and two stale code comments brought up to date. No behavior change; the reference hashes are unchanged.
- **M1-C step 2, proposals:** write proposals in `DECISIONS.md` for (a) regard-weighted choices of whom to talk to, visit and sit out with; (b) children of friendly households playing together; (c) a "help a neighbor" order carrying meals from your pantry to a household that has run short; (d) a "host a visit" order; (e) whether day-level work runs for a game's first day. Also P-029, the policy for Godot's `.uid` and `.import` files (drafted in `ARCHITECTURE.md` §5). Then wait for Derek.
- **Research track, in parallel:** reading the full-resolution 1951 Sanborn sheet 62 for the Oliver Street end of Maynard Street (finding F-058, `probable`). Done by another agent in `docs/research/`; it enters no data into the game.

## 2. M1-P rounds

All presentation only (D-058): the simulation, data and reference hashes were not changed by any round, except that round 2's goals added a read-only report (`sim/reports/week_goals.gd`, D-059). Details of each file are in `ARCHITECTURE.md` §5.

| Round | Date | What it built |
|---|---|---|
| 1 | 2026-11-15 | Interface theme in code (paper, teal, mustard, cherry), top bar, need bars, household tabs, sheets as cards; the street redrawn (gabled houses, brick store, trees, lamps, cars, shadows, evening light, walking figures); zoom and pan, clicks on release |
| 2 | 2026-11-15 | Things to try this week (D-059) as a card with "Done:" toasts; welcome card; F follows; chimney smoke, flowers, birds, porch lights; day and night ambience |
| 3 | 2026-11-15 | Title screen; settings (volumes, full screen) in `user://settings.cfg`; portrait and mood, money ledger, neighbors by warmth; the weekly paper; a pool of fourteen goals; porches, awnings, poles, more varied people |
| 4 | 2026-11-16 | Order path and marker, click ripples, swinging doors, a cat and a dog, hover card; the building page; first-time tips; tooltips; interface sounds and an evening music piece; window title and minimum size |
| 5 | 2026-11-16 | The map drawn in layers (still-camera draw time about 5–9 ms down to 1.4–3.3 ms); labels kept inside the map; finding things from the feed and lists; How to play (H, F1); F12 pictures; speed gauge |
| 6 | 2026-11-16 | Mini-map; street label modes (L); morning mist; double-click to follow; feed filters and folding; settings in sections; Large text; Tab cycling; colour-independent cues |
| 7 | 2026-11-16 | Trackpad pinch and two-finger scroll; person menu (right-click) and person page; story cards; a furnished home cutaway; the saved game's picture and menu card |
| 8 | 2026-12-17 | Postcard view (V); folding cards; week-on-week paper and "Week N"; mood icons and conversation pictures; `motion.gd` timings; several layout fixes |

Known from the rounds, not acted on:

- **The goals are easy.** Left alone, the default seed completes all seven in the first week. Thresholds are constants in `week_goals.gd`.
- "Make a friend" reads current regard, so it stays done in later weeks, and a past week's paper shows today's regard.
- For a household with Saturday shifts, "A full week's work" could show done on Friday and then missed, because a Saturday absence is logged on Sunday. The player's household works weekdays only.
- A slow double-click (OS interval over 250 ms) on a person can still order a talk before following.
- Draw time at 21:00 is near the 4 ms target (3.6–4.1 ms normal, up to 5 ms in the postcard view); worth a look if the Mac stutters at night.
- Not exercised by a person in the cloud: dragging, wheel zoom, hover, F-follow, trackpad gestures (injected events only), F12; nobody has listened to the ambience (checked by measurement).

## 3. Test status

Run in the cloud on Linux, Godot 4.7.2 stable, on 2026-12-17 at M1-C step 1:

| Command | Result |
|---|---|
| `godot --headless --path game --script res://tests/run_tests.gd` | `112 tests, 2246 checks, 0 failed` |
| `godot --headless --path game --script res://tools/validate_data.gd` | `Data validation: 0 error(s).` |
| `xvfb-run godot --path game -- --self-check` | `SELF-CHECK  passed` (with `--headless` it fails spuriously; see §6) |
| `godot --headless --path game --script res://tools/run_days.gd -- --days 3 --seed 1950` | hash `609012b31177b5e61809d25fd118507f1cc5fb658eb55d7ac31fc58458e494b5` (unchanged) |
| `godot --headless --path game --script res://tools/run_decade.gd -- --seed 1950` | `Events logged: 5388`, hash `9d475ec1085756455fbc51a0322e45d9fca9fc497ca07a744adf06b2506014bb` (unchanged) |
| `godot --headless --path game --script res://tools/playtest_week.gd` | hash `109ad66bc899bdf3db4356d62c3913b40abf64999e34050c683832868f176911` (unchanged) |

M1-C will change behavior, so step 8 records new reference hashes in the README and here.

## 4. Remaining tasks, in order

1. Done: step 1 documents committed; step 2 proposals P-024 to P-029 recorded in `DECISIONS.md`. **Waiting for Derek to confirm, change or reject them.** Nothing of steps 3 to 8 starts before he does.
2. Research track: the full-resolution 1951 and 1957 sheet 62 have been read (findings F-059 to F-065, all `probable`). Derek fills in the "Derek confirms?" column of `docs/research/MAYNARD_CONFIRMATION.md` and answers its questions; the crops are in his folder under `Claude outputs/maynard_crops/` (not in the repository). Nothing enters `data/historical/` until he confirms (D-037).
3. M1-C steps 3 to 7: implement the confirmed proposals one at a time, each with tests and exact-save coverage for any new state, and the systems table in `GAME_DESIGN.md` updated for anything new the player experiences.
4. M1-C step 8: playtest the week (unattended runs plus Derek), record new reference hashes in the README and here, and check the done-when list in `ROADMAP.md`.
6. Still open from M1: pacing questions 2, 3, 4, 5 and 7 in `M1_PLAYTEST.md` (changing them alters the simulation and needs Derek); tuning the goals' difficulty.

## 5. Earlier sessions

The per-round M1-P notes that used to be here are condensed into §2. Older history is in `ROADMAP.md`, the `DECISIONS.md` change log and the git log.

## 6. Gotchas

Everything in section 8 of an earlier version of this file (in git history) still holds (git in Derek's folder needs delete permission; commit as Derek with the no-reply address; never touch `iuvonauts`; `const preload`, no `class_name`; untyped declarations are errors). Additionally:

- Godot is not installed on Derek's Mac's Linux shell. Work in a cloud copy made from a `git bundle` of his folder, and bring commits back with `git format-patch` and `git am --committer-date-is-author-date`.
- Decorations use `String.hash()` and their own `RandomNumberGenerator`s, never the simulation's streams. Keep it that way so the simulation hash cannot change because of drawing.
- Map clicks now fire on mouse **release** (so dragging the view does not click). Right-click still fires on press.
- The HUD agent's sheet backdrop blocks clicks on the map while a sheet is open; keyboard handling is unchanged.
- The self-check needs a display since the M1-P rounds: with `--headless` it reports spurious problems (panel sizes, "the map could not be pictured"), differently each run. Run it under `xvfb-run` in the cloud.
- `.uid` files are half committed (17 under `game/view/`, the rest untracked) and `.import` files never; leave them as they are until Derek decides P-029 (see `ARCHITECTURE.md` §5).
- Another agent may be editing `docs/research/` at the same time; do not touch it from documentation or code work.
