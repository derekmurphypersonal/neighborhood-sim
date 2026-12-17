# Handoff

Last updated: 2026-12-17, by Claude (Opus 5.5), at M1-C step 7 (visibility and goals).

This file says what is in progress and what is next. Settled matters are in [DECISIONS.md](../DECISIONS.md) and [ROADMAP.md](ROADMAP.md) and are not repeated here. Read `DECISIONS.md` first, then this.

## 1. Session goal

M1 is accepted (D-048) and the M1-P polish pass (D-057, D-058, D-059) is finished after eight rounds. Derek has approved working on the next milestone, **M1-C "Neighbors who matter"** (see [ROADMAP.md](ROADMAP.md)): make the one-week game on Fixture Street matter, so relationships change what residents do and the player has a few household choices with real costs. No M2 systems.

M1-C steps 3 to 8 are authorized (D-060 to D-065). Progress, one commit per step:

- **Step 3, done:** regard steers choices (D-060) and a game's first day gets its birthdays (D-064). Regard thresholds are tuning values shared by the simulation, `week_goals.gd` (now takes `tuning`) and `Describe.relationship_word(tuning, ...)`. Tests in `game/tests/test_neighbors.gd`. Behavior changed, so the reference hashes in the README are stale until step 8 records new ones.
- **Step 4, done:** children of friendly households play together (D-061), as `play_together` actions settled through the conversation code (a `conversation` event with `play: true`). Observation for step 8: children play rarely in the unattended week (9 play sessions on the default seed, M1 pacing question 3), so D-061 seldom fires on its own; tests set up the moment directly.
- **Step 5, done:** "Bring meals to a neighbor" (D-062). `Simulation.order_refusal()` gives the reason an order would be refused without changing anything; the view uses it to grey the person-menu row ("Bring 6 meals to the ... household") and the person page's "Bring 6 meals" button and to say why when chosen. Feed line, story card ("A HELPING HAND"), toast. Tests in `test_household_orders.gd`; save tests for the order waiting (also while a talk plays out) and at the door after delivery. On Fixture Street the walk takes under a minute, so a helper is never "on the way" between two ticks.
- **Step 6, done:** "Invite a neighbor over" (D-063), in the new `sim/systems/visits.gd`; the invitation is saved in `WorldState.invitation`. The cutaway shows the guest as "Name (guest)"; the household panel shows "Guest: ..." while one is pending or there; person menu row and person-page button (greyed with the reason; page buttons now take a fourth item to disable them); feed lines, a story card ("A GUEST AT HOME") on arrival, toasts for regrets and the end of the visit. The self-check now checks the person menu's two new rows against `order_refusal`. Screenshot flags `--show visit` (invites the best-known neighbor and runs into the visit) and `--show person_menu`.
- **Step 7, done:** goals "Help a neighbor in need" and "Have a neighbor over" join the pool (sixteen now), and thresholds are raised (see `ARCHITECTURE.md`, weekly goals). Unattended, the default seed's first week now does 4 of the 7 shown (meet the whole street, get around the street and have a neighbor over are missed); over seeds 1950 to 1955 it is 3 to 6 of 7, and 62 of 96 pool goals. Help and visits already had feed lines and story cards (steps 5 and 6); friends seeking each other show in the feed and activity bubbles ("Sitting out with ...", "Playing with ...", "played together"), with no extra story card.
- **Next, step 8:** run everything, record the new reference hashes, M1-C section in `M1_PLAYTEST.md`, screenshots.
- Then 5 bring meals (D-062), 6 invite a neighbor over (D-063), 7 visibility and goals (raise thresholds; target about half of the shown goals done unattended), 8 run everything, record hashes, M1-C section in `M1_PLAYTEST.md`, screenshots.

Choices made while implementing that Derek may want to look at are recorded as proposals in `DECISIONS.md` as they arise.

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

- **The goals were easy** (all seven done unattended in week one); addressed at M1-C step 7. Thresholds are still constants in `week_goals.gd`.
- "Make friends" (formerly "Make a friend") reads current regard, so it stays done in later weeks, and a past week's paper shows today's regard.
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

1. Derek confirmed P-024 to P-029 (D-060 to D-065) and the Maynard Street readings in general (D-066, D-067). M1-C steps 3 to 8 are authorized and in progress: 3 regard-weighted choices, 4 children play together, 5 bring meals to a neighbor, 6 invite a neighbor over (guest shown in the home cutaway), 7 visibility and goals (raise thresholds), with D-064 (first-day birthdays) done alongside step 3; 8 playtest and new reference hashes.
2. Research track: readings confirmed. Entering Maynard Street as historical area data (`data/historical/`, provenance per row as set out in `docs/research/MAYNARD_CONFIRMATION.md`) is the next step, **to be authorized by Derek**; swapping the scenario from Fixture Street to Maynard Street is a later step again.
3. Still open from M1: pacing questions 2, 4, 5 and 7 in `M1_PLAYTEST.md` (question 3, children's play, is addressed by D-061).

## 5. Earlier sessions

The per-round M1-P notes that used to be here are condensed into §2. Older history is in `ROADMAP.md`, the `DECISIONS.md` change log and the git log.

## 6. Gotchas

Everything in section 8 of an earlier version of this file (in git history) still holds (git in Derek's folder needs delete permission; commit as Derek with the no-reply address; never touch `iuvonauts`; `const preload`, no `class_name`; untyped declarations are errors). Additionally:

- Godot is not installed on Derek's Mac's Linux shell. Work in a cloud copy made from a `git bundle` of his folder, and bring commits back with `git format-patch` and `git am --committer-date-is-author-date`.
- Decorations use `String.hash()` and their own `RandomNumberGenerator`s, never the simulation's streams. Keep it that way so the simulation hash cannot change because of drawing.
- Map clicks now fire on mouse **release** (so dragging the view does not click). Right-click still fires on press.
- The HUD agent's sheet backdrop blocks clicks on the map while a sheet is open; keyboard handling is unchanged.
- The self-check needs a display since the M1-P rounds: with `--headless` it reports spurious problems (panel sizes, "the map could not be pictured"), differently each run. Run it under `xvfb-run` in the cloud. Even under `xvfb-run` it occasionally (about one run in four at M1-C step 5) reports "the panels did not come back where they were" with the feed a few pixels shorter after the postcard view; rerunning passes. A timing matter in the slide animation, not looked into.
- `.uid` files are half committed (17 under `game/view/`, the rest untracked) and `.import` files never; leave them as they are until Derek decides P-029 (see `ARCHITECTURE.md` §5).
- Another agent may be editing `docs/research/` at the same time; do not touch it from documentation or code work.
