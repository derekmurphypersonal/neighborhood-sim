# Handoff

Last updated: 2026-12-31, by Claude (Opus 5.6). **Built last (D-126 to D-128; P-072 to P-074, not yet played by Derek):** the inside of every house and the store on going in; saves that load whatever version wrote them; incidents, stories in steps, pastimes and more everyday choices ([YEAR.md](YEAR.md) §3). Before that: **M2 is a release candidate: [RELEASE_M2.md](RELEASE_M2.md) has what it contains and the checklist; most of what is left is Derek's (play it, check it on the Mac, confirm P-070 to P-074, answer Q-025).** P-061 to P-069 are confirmed as D-117 to D-125; older text here uses the P-numbers. **D-116:** the weather (P-070; `sim/systems/weather.gd`, `test_weather.gd`; [YEAR.md](YEAR.md) §3) and a steady fence on the title screen (whether a post was drawn hung on how a sum rounded; and each post crossed to its next pixel at its own moment, so the street now moves by whole pixels). Not yet played by Derek. Nothing else is in progress.

This file says what is in progress and what is next. Settled matters are in [DECISIONS.md](../DECISIONS.md) and [ROADMAP.md](ROADMAP.md) and are not repeated here. Read `DECISIONS.md` first, then this.

## 00. Done: M2, first stage, "A Year on the Block"

- **What it is, its rules and its limits:** [YEAR.md](YEAR.md). P-054 to P-060 are confirmed (D-104 to D-110). Question Q-024 (who reads the 1950 sources) awaits Derek.
- **Where it is:** `sim/systems/skip.gd`, `life.gd`, `history.gd`; `sim/reports/while_away.gd`; `view/skip_card.gd`, `away_page.gd`, `news_page.gd`, `life_words.gd`; data in `historical/timeline/`, `fiction/life/`, `tuning/life.json`; tests in `test_life.gd`.
- **Checked:** a run from April 1950 to June 1951 by "next event" (84 stops, no errors), the tests, and the self-check, which skips a day, stops a week partway, opens all 24 news pages and answers a choice. The storm, the smoke and the blackout were looked at in pictures.
- **Not checked by a person:** the sources of the 24 events. Derek has played it since and accepted its parts as they came (D-115, D-116).
- **Since 2026-12-31** a script error in the middle of a test fails that test (`tests/error_listener.gd`).

## 0. Done: M1-E, "Your life at 62 Maynard"

Authorized as D-070; the specification is [MAIN_CHARACTER.md](MAIN_CHARACTER.md). The simulation half is built in steps, one commit each; the creation screen (`game/view/create_family.gd`, `figure_art.gd`) and the redesigned main screen are built by others.

- **Step 1 done, the family** (`game/sim/family.gd`, `data/fiction/jobs.json`). The player's household lives at No. 62, the Corlands at No. 60.
- **Step 2 done, one person to play** (`game/sim/systems/main_character.gd`, `game/sim/world/footpaths.gd`).
- **Step 3 done, the story** (`game/sim/reports/story.gd`, `data/fiction/story/settling_in.json`).
- **Step 4 done, the playthrough** (`game/tools/play_story.gd`): follows the card for eight days with three families; every step done, nothing refused.
- **Step 5 done, the screens.** `create_family.gd` and `figure_art.gd` (the creation screen, and everyone's look); `world_view.gd` and `home_view.gd` (the street and the home); `play_screen.gd` and the small cards round them (P-053). What was built and chosen is in MAIN_CHARACTER.md §6 "As built"; which file does what is in ARCHITECTURE.md §5.
- **Checked by playing** in the cloud with real mouse and key events, day one from the title screen by the story card alone, a night, a working day, talks, a guest, every panel, refusals, Large text and Fixture Street, looking at pictures at each stage. Derek has since played it.
- **Step 6 done, the feel:** you are seen to walk instead of dashing, meals and talks do not keep you waiting, an order given mid-walk turns you where you are, the camera holds still under an open menu, and the scenery takes turns to change with the light (`pace.gd`, `play_screen.gd`, `world_view.gd`; `walked_percent` in `main_character.gd`).
- **Judged:** Derek played it and accepted it (D-074).

### What the screen uses from the simulation

**Starting.** `Family.default_family(world)`, `Family.problems(family, world)`, `Family.job_choices(world, age)`, `Family.apply(world, family)` then `Simulation.new_game(made_world, seed)`. Loading needs only the plain world from `WorldLoader.load_world`.

**State.** `state.main_character_id` ("" on Fixture Street and in old saves until the view calls `MainCharacter.adopt()`), `state.main_character()` (record or {}), `state.day_off` ({} or {day, reason: "asked"|"moving_in"}), `state.invitation`. A person has `sex` ("female", "male", or "" on Fixture Street and in old saves), `look` ({skin, hair, hair_color, clothes} or {}), `role`, `job_id` (name in `world["jobs"][id]["name"]`).

**Orders**, always `simulation.give_order(main_character_id, order)`, which returns "" or the reason in words; `simulation.order_refusal(id, order)` gives the same words without doing anything. An order may carry `walked_percent`, how much of this minute's walk has been seen. An order acts at once: `person["action"]` is the new one on return, and the walk starts with the next tick.

| Order | Suggested words |
|---|---|
| `{"kind": "walk_to", "x": inches, "y": inches}` | click on the ground (area coordinates; ends beside a building, never in it) |
| `{"kind": "steer", "x": inches, "y": inches}`, `{"kind": "stand_in", "room_id": id}`, `{"kind": "step_out"}` | the arrow keys (P-063): a step to a spot outdoors, at once; into a room without doing anything there; out of the door |
| `{"kind": "go_home"}`, `{"kind": "stop"}` | Go home; Stop |
| `{"kind": "gather"}`, `{"kind": "join"}` | Gather round the radio; Join in (a gathering on the street) |
| `{"kind": "save_for", "thing_id": id}`, `"buy"`, `{"kind": "put_by", "cents": n}`, `{"kind": "take_back"}` | the page "For the house" |
| `{"kind": "ask_in", "other_id": id}` | Ask them in: someone who is at your door (P-064) |
| `{"kind": "go_to", "place_id": building}` | Walk to the front |
| `{"kind": "enter", "place_id": store}`, `{"kind": "shop"}` | Go in; Buy groceries |
| `{"kind": "go_in", "place_id": house}`, `{"kind": "have_cup"}` | Go in; Have a cup of something (P-072). `stand_in` works in any building with an inside |
| `{"kind": "look_in"}` | See what's going on: goes over to the incident there is (P-074) |
| `{"kind": "eat"}`, `{"kind": "sleep"}`, `{"kind": "pastime"}` | Eat (kitchen); Sleep (bedroom); Enjoy a pastime (living room) |
| `{"kind": "use_room", "room_id": id}` | the same by room; a spare room is just stood in |
| `{"kind": "talk_to", "other_id": id, "approach": "chat"}`, or `"ask"`, `"joke"` | Friendly chat; Ask about them; Share a joke. For someone indoors: Call on (name), in the menu of the house or store |
| `{"kind": "ask", "other_id": family member, "request": "groceries"}`, or `"come_home"`, `"go_out"` | Get the groceries; Come home; Get some air |
| `{"kind": "go_to_work"}`, `{"kind": "take_day_off"}` | Go to work; Take today off (at work: leave early) |
| `{"kind": "bring_meals", "household_id": id}`, `{"kind": "invite", "other_id": id}` | Bring meals; Invite over |

The story's `how` texts use the words above; change both together.

**Work.** `simulation.work_today()` is {} or {leave, back, minutes_until, day_off, reason, at_work} (`leave` and `back` in minutes after midnight). Ask the player when `minutes_until` is small and `day_off` is false; with no answer they go.

**Actions new to draw:** `walk_to` (going to, then standing at, a point), `wait` (staying put, indoors or out; `spot` keeps the room). `call_on` is on the way to someone or waiting for them; its `tx`, `ty` follow the person. `SimDate.clock_words(minute)` gives "8:30 am".

**The story card.** `Story.current(state, world, clock)` as in MAIN_CHARACTER.md §5. It reads the whole log, so work it out when the simulation has advanced, not every frame. `target` is {kind: "person"|"building"|"room", id}.

**Events new or changed.** All have `id`, `day`, `minute`, `type`, `importance`.
- `conversation`: `approach` ("chat", "ask", "joke", or "" when the main character did not choose) and `outcome` ("well", "fine", "flat" for the other person; "" when the main character was not in it). Regard of the other person: `a_change` if `a` is the other person, else `b_change`.
- `order_failed`: reasons `asleep` and `busy` besides `away`, `closed` and `meals`.
- `moved_in` {person_id, household_id, place_id}; `asked_family` {person_id, other_id, request}; `missed_work` as before.
- `supper` {other_id, line_id, with_ids}; `family_evening` {with_ids}; `put_by`, `bought_thing` {thing_id}; `street_event` {event_id, home_id, eve}; `joined_in` {event_id, with_ids}; `turned_out_well` {person_id, item_id}. A `conversation` may carry `learned`, or `about` with `step`.
- `incident`, `incident_over` {person_id, second_id, incident_id, place_id}: begun (not in the News), and ended with nobody taking a hand; if the main character did, there is a `chose` instead, which also has `second_id`. `called_in`, `had_cup` {person_id: you, other_id: host, place_id}.
- `greeted` {person_id, other_id: you, how: "hello"|"knock"}; `friend_came` {person_id, other_id: you, reason: "hello"|"meals"|"favor", missed, meals?}; `time_passed` {person_id, days}. A `conversation` may carry `told`, the ID of the event a friend passed on.
- `main_did` {person_id, what, place_id, with_ids}: the main character began to `eat`, `sleep`, `pastime`, `work`, `walk`, `look_around`, or left home (`go_out`). `with_ids` are family awake in the same building. For the story, not for the feed.

## 1. Session goal

M1-D, "Maynard Street" (D-069): move the game from the fictional Fixture Street to the real Oliver St. end of Maynard St., in two parts. **Both parts are done.** Part 1 entered the area as historical data; part 2 (§1b) put an invented scenario on it and made it the default game.

What part 1 did (commits "Research: scale, orientation…", "Data: Maynard St. area…", "Load and check researched areas…", and the documentation commit):

- **Research.** Findings F-066 to F-070 (`docs/research/FINDINGS.md`), measured by Claude from the full-resolution 1951 and 1957 sheets 62, **not checked by a person**: the sheet's printed scale bar (100 ft to the inch) and the narrower drawing of streets down the sheet (two scales adopted, F-066); **the sheet's north arrow points left, so block 24 ("north side" in the worksheet) is the east side of Maynard St.** (row labels kept); the sheet is a 1926 "New Sheet" brought up to date; Oliver St. is printed 40 ft; 67 and 73 share one lot outline on both sheets; by 1957 the two vacant lots are one lot holding No. 63. All readings and the pixel-to-feet conversion are in `research/sanborn/maynard_measure.py`.
- **Data.** `data/historical/areas/maynard_street/`: `area.json` (area record with boundary and coordinate reference, 3 exits), `streets.json` (Maynard St., Oliver St.), `lots.json` (22), `buildings.json` (25: 16 dwellings, 8 garages, the store at 178 Oliver St.). Statuses as set by D-066: verified identities and attributes, probable geometry and medium elements (field level), hypothesis porches and presence in April 1950, `between_sources` dates for No. 63 and the "A1" garage. No `institution` record: the store's name and hours are not documented. How to read it: `data/historical/README.md` and `docs/WORLD_DATA_MODEL.md` §13.
- **Code.** `WorldLoader.load_area()`; area files are no longer rounded to whole numbers on reading (they were, unless the file had an `area_name` header, which would have cut the tenths off a multi-file area); unknown lots are reported. The validator requires a logged finding on every historical record and validates `field_provenance`; the validation tool loads every historical area. New `game/tests/test_historical_area.gd`; validator tests extended.
- **Proposals** P-034 (coordinate reference), P-035 (building representation), P-036 (area extent and exits), P-037 (record shapes, findings rule); open question Q-021 (which records a scenario uses on its start date). Since confirmed (D-079 to D-083).
- **Picture for checking**: an overlay of every lot and footprint on the 1951 image was drawn and looked at until the outlines sat on the drawn buildings (No. 63 also on the 1957 image). It is a scratch file in the cloud workspace (`/tmp/maynard_check/overlay_1951.png`), not committed; to redraw it, map the data back to pixels with the inverse of the conversion in `research/sanborn/maynard_measure.py`.

## 1b. Part 2 (done)

Part 2 is being built in six steps, one commit each (task list in §1a and the session brief): (1) Q-021 and the store as fiction, (2) floor plans, (3) the scenario, (4) Maynard as the default game and its wording, (5) the map view, (6) runs, hashes and documents.

- **Step 1 done:** the loader keeps only records valid on the scenario's start date (P-038, answers Q-021) and lets a scenario add fictional institutions to its area (P-039); `Area` keeps the exterior facts (half story, construction, roof, porches, field provenance) for the building page; the validator checks `valid` dates; new `game/tests/test_scenario_overlay.gd`. Fixture behaviour unchanged.
- **Step 2 done:** four fictional floor plans (`data/fiction/interiors/floor_plans.json`) for `dwelling` and `store`, with `front_side`; the loader refuses a plan that does not fit its footprint (P-040).
- **Step 3 done:** the name pool (P-041) and the scenario `maynard_street_spring_1950` (P-042).
- **Step 4 done:** New game starts Maynard Street; Fixture Street with `-- --scenario fixture_street_spring_1950` (also for `--self-check` and `--screenshot`, which default to Maynard); Continue and Load use the save's own scenario (P-044). Every on-screen statement of what the place is comes from the area data through `describe.gd`'s `place()` (P-043; four descriptive fields added to the Maynard area record): teal badge in every view, title subtitle and note, welcome, help, the weekly paper's line, the building page's stamp; the fixture keeps its red "FICTIONAL TEST STREET". The building page for a documented building shows the record: readings with status dots, how each uncertain part is known, dates, sources, credit line (P-045). The self-check passes on both scenarios and now checks the badge words and that every Maynard building shows a record.
- **Step 5 done:** world_view draws the Maynard area (P-047): Oliver St. meeting Maynard St. at a T with sidewalks and cut curbs, streets running on only past exits, garages as flat-roofed outbuildings with invented driveways, 1½-story houses lower with steeper roofs and dormers, porches where mapped, the frame store in clapboard with its awning and the scenario's label, fences and street furniture kept off streets and drives, fewer overlapping bubbles and pills when zoomed out. Walks between the two streets turn at the corner (P-046, `Area.route`; fixture hashes unchanged, Maynard's change). Draw time with 53 residents at zoom 1, still camera (temporary harness, view only, under xvfb in the cloud VM): about 1.8–2.8 ms by day and 2.9–3.6 ms at 21:00; the fixture 1.5 / 1.9 ms on the same harness. Screenshots in `/tmp/shots/` of the cloud workspace (not committed).
- **Step 6 done:** runs recorded (§3); Maynard hashes in the README beside the fixture's; the README's play section describes Maynard as the default and how to start the fixture; `docs/M1_PLAYTEST.md` §7 compares the Maynard unattended week with the fixture's and §8 is left for Derek's judgment; ROADMAP, CLAUDE.md "Current phase", GAME_DESIGN, ARCHITECTURE and WORLD_DATA_MODEL updated.

## 1a. What part 2 needed (all handled)

Q-021 is answered by P-038; the store's kind and hours are fiction by P-039; floor plans by P-040; the scenario by P-041 and P-042; the presentation by P-043 to P-047. Still true: a person should look at the overlay picture and the measured lots before the geometry is relied on, and the "A1"/"J." meaning and porch readings stay as they are (D-066).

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

Run in the cloud on Linux, Godot 4.7.2 stable, on 2026-12-31:

| Command | Result |
|---|---|
| `godot --headless --path game --script res://tests/run_tests.gd` | `311 tests, 16749 checks, 0 failed`. |
| `godot --headless --path game --script res://tools/validate_data.gd` | `Data validation: 0 error(s).` |
| `xvfb-run -a -s "-screen 0 1600x900x24" godot --path game -- --self-check` (Maynard Street) | `SELF-CHECK  passed` (exit 0) |
| the same with `--scenario fixture_street_spring_1950` | `SELF-CHECK  passed` (exit 0) |
| `play_story.gd` | every step done by all three families, 0 troubles (exit 0) |
| `run_days.gd -- --days 3 --seed 1950` | `b53f59b98786e91994c2c1f1c516d9995594410606530fd6c1da858f052097d6` |
| `run_decade.gd -- --seed 1950` | `Events logged: 5388`, `24e2dab9d34093b10e14f0aec0cdf5aa4119d606c99173810e911cd69e7f48aa` |
| `playtest_week.gd` | `99cf147bfecd5de63f52f8d15551049568668beb17f5c0d514e05cff56344afc` |
| `run_days.gd -- --days 3 --seed 1950 --scenario maynard_street_spring_1950` | `5a1cf095380a7d110d3257093dd46142cdeccb9d62474a5752270aaef5bd813a` |
| `run_decade.gd -- --seed 1950 --scenario maynard_street_spring_1950` | `Events logged: 33156`, `0806262076c57587b742c8a6ada2d0e7818b5d3bd235d12e8050f3f38b272417` |
| `playtest_week.gd -- --scenario maynard_street_spring_1950` | `2ad12cbe17d1ecc14ff95b293a62d2b1883bffbd059327b3b8d708c0f05b9177` |

**2026-12-31.** Maynard Street's hashes changed with P-072 to P-074. Fixture Street's changed only because an action has a new field, `what`, empty there; with that field left out, its state after three days still hashes to `befd8ee9…`.

**2026-12-29.** Only Maynard Street's hashes changed: people come in from the rain.

**2026-12-28.** Only Maynard Street's hashes changed: neighbors greet the main character instead of beginning talks (P-064), and the family, the gatherings and the rest of D-115.

**2026-12-23.** Only Maynard Street's hashes changed: bills, two more residents and the new couples.

**At M2's first stage.** Only Maynard Street's did: its state now holds life events, and its people have holidays, illnesses and news to talk about.

**At M1-E.** Fixture Street: new fields in the records only. With those fields left out, its state at the end of every day of a week is identical to the state before M1-E, with seeds 1950, 3 and 11; the hunger rule (P-051) never came into play in those runs. Maynard Street: the family moved to No. 62, the game starts at 07:00, and the main character lives by the new rules.

**The unattended week on Maynard Street** (`playtest_week.gd`): nobody starves any more (lowest hunger 10 of 100; before, one resident reached 0); 15 person-hours of hunger below 20 (23 before). The main character left alone goes to work, eats and sleeps, but her company and fun fall to 0, because left alone she looks for neither (MAIN_CHARACTER.md §4): that is the player's part. A week's things to try: 3 of 7 done unattended (5 before).

## 4. Remaining tasks, in order

1. The checklist in [RELEASE_M2.md](RELEASE_M2.md) §2. Watch whether friends come too often or too seldom (`friend_*` in `data/tuning/life.json`), whether saving is too quick, and whether it is too wet or too white (`wet_*`, `cold_spell_percent`, `snow_*`). Whether there is too much or too little going on (`incidents_min`, `incidents_max`, `surprise_per_mille`, `arc_per_mille`).
2. Suggested, not authorized: clearing your own walk, or a neighbor's, after snow (P-070 gives the depth to hang it on).
3. Optionally check the measured geometry against the overlay picture (§1) and run the checks on the Mac (§3).

Known, not acted on: the storekeeper misses a day's pay on Saturday because she spends too much of it talking (talk does not count as minutes at work; seen before M1-E too); friendship forms more slowly on a street of 53.

## 5. Earlier sessions

The per-round M1-P notes that used to be here are condensed into §2. Older history is in `ROADMAP.md`, the `DECISIONS.md` change log and the git log.

## 6. Gotchas

Everything in section 8 of an earlier version of this file (in git history) still holds (git in Derek's folder needs delete permission; commit as Derek with the no-reply address; never touch `iuvonauts`; `const preload`, no `class_name`; untyped declarations are errors). Additionally:

- Godot is not installed on Derek's Mac's Linux shell. Work in a cloud copy made from a `git bundle` of his folder, and bring commits back with `git format-patch` and `git am --committer-date-is-author-date`.
- Decorations use `String.hash()` and their own `RandomNumberGenerator`s, never the simulation's streams. Keep it that way so the simulation hash cannot change because of drawing.
- Map clicks now fire on mouse **release** (so dragging the view does not click). Right-click still fires on press.
- The self-check and screenshots need a display: run them under `xvfb-run` in the cloud. With software drawing the self-check takes about two minutes.
- Everything clicked in the self-check goes through `game/view/hands.gd`, which finds buttons by their words; changing a label may need the same change in `self_check.gd` and in the story's texts.
- A full-screen control added to a parent already on screen needs `set_anchors_and_offsets_preset`; `set_anchors_preset` alone leaves it with no size, and clicks go through it.
- `.uid` and `.import` files are committed (D-065); commit the new ones a new script brings.
- Another agent may be editing `docs/research/` at the same time; do not touch it from documentation or code work.
