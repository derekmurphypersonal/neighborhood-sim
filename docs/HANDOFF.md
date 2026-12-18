# Handoff

Last updated: 2026-12-18, by Claude (Opus 5.5), during **M1-D part 2** (steps 1 to 5 committed; step 6, runs and documents, next). M1-C is accepted (D-068); M1-D is authorized (D-069).

This file says what is in progress and what is next. Settled matters are in [DECISIONS.md](../DECISIONS.md) and [ROADMAP.md](ROADMAP.md) and are not repeated here. Read `DECISIONS.md` first, then this.

## 1. Session goal

M1-D, "Maynard Street" (D-069): move the game from the fictional Fixture Street to the real Oliver St. end of Maynard St., in two parts. **Part 1 (this session) is done: the area as data only.** Part 2, the scenario, is for a later session.

What part 1 did (commits "Research: scale, orientation…", "Data: Maynard St. area…", "Load and check researched areas…", and the documentation commit):

- **Research.** Findings F-066 to F-070 (`docs/research/FINDINGS.md`), measured by Claude from the full-resolution 1951 and 1957 sheets 62, **not checked by a person**: the sheet's printed scale bar (100 ft to the inch) and the narrower drawing of streets down the sheet (two scales adopted, F-066); **the sheet's north arrow points left, so block 24 ("north side" in the worksheet) is the east side of Maynard St.** (row labels kept); the sheet is a 1926 "New Sheet" brought up to date; Oliver St. is printed 40 ft; 67 and 73 share one lot outline on both sheets; by 1957 the two vacant lots are one lot holding No. 63. All readings and the pixel-to-feet conversion are in `research/sanborn/maynard_measure.py`.
- **Data.** `data/historical/areas/maynard_street/`: `area.json` (area record with boundary and coordinate reference, 3 exits), `streets.json` (Maynard St., Oliver St.), `lots.json` (22), `buildings.json` (25: 16 dwellings, 8 garages, the store at 178 Oliver St.). Statuses as set by D-066: verified identities and attributes, probable geometry and medium elements (field level), hypothesis porches and presence in April 1950, `between_sources` dates for No. 63 and the "A1" garage. No `institution` record: the store's name and hours are not documented. How to read it: `data/historical/README.md` and `docs/WORLD_DATA_MODEL.md` §13.
- **Code.** `WorldLoader.load_area()`; area files are no longer rounded to whole numbers on reading (they were, unless the file had an `area_name` header, which would have cut the tenths off a multi-file area); unknown lots are reported. The validator requires a logged finding on every historical record and validates `field_provenance`; the validation tool loads every historical area. New `game/tests/test_historical_area.gd`; validator tests extended.
- **Proposals** P-034 (coordinate reference), P-035 (building representation), P-036 (area extent and exits), P-037 (record shapes, findings rule); open question Q-021 (which records a scenario uses on its start date). None confirmed.
- **Picture for checking**: an overlay of every lot and footprint on the 1951 image was drawn and looked at until the outlines sat on the drawn buildings (No. 63 also on the 1957 image). It is a scratch file in the cloud workspace (`/tmp/maynard_check/overlay_1951.png`), not committed; to redraw it, map the data back to pixels with the inverse of the conversion in `research/sanborn/maynard_measure.py`.

## 1b. Part 2 progress (in progress)

Part 2 is being built in six steps, one commit each (task list in §1a and the session brief): (1) Q-021 and the store as fiction, (2) floor plans, (3) the scenario, (4) Maynard as the default game and its wording, (5) the map view, (6) runs, hashes and documents.

- **Step 1 done:** the loader keeps only records valid on the scenario's start date (P-038, answers Q-021) and lets a scenario add fictional institutions to its area (P-039); `Area` keeps the exterior facts (half story, construction, roof, porches, field provenance) for the building page; the validator checks `valid` dates; new `game/tests/test_scenario_overlay.gd`. Fixture behaviour unchanged.
- **Step 2 done:** four fictional floor plans (`data/fiction/interiors/floor_plans.json`) for `dwelling` and `store`, with `front_side`; the loader refuses a plan that does not fit its footprint (P-040).
- **Step 3 done:** the name pool (P-041) and the scenario `maynard_street_spring_1950` (P-042).
- **Step 4 done:** New game starts Maynard Street; Fixture Street with `-- --scenario fixture_street_spring_1950` (also for `--self-check` and `--screenshot`, which default to Maynard); Continue and Load use the save's own scenario (P-044). Every on-screen statement of what the place is comes from the area data through `describe.gd`'s `place()` (P-043; four descriptive fields added to the Maynard area record): teal badge in every view, title subtitle and note, welcome, help, the weekly paper's line, the building page's stamp; the fixture keeps its red "FICTIONAL TEST STREET". The building page for a documented building shows the record: readings with status dots, how each uncertain part is known, dates, sources, credit line (P-045). The self-check passes on both scenarios and now checks the badge words and that every Maynard building shows a record.
- **Step 5 done:** world_view draws the Maynard area (P-047): Oliver St. meeting Maynard St. at a T with sidewalks and cut curbs, streets running on only past exits, garages as flat-roofed outbuildings with invented driveways, 1½-story houses lower with steeper roofs and dormers, porches where mapped, the frame store in clapboard with its awning and the scenario's label, fences and street furniture kept off streets and drives, fewer overlapping bubbles and pills when zoomed out. Walks between the two streets turn at the corner (P-046, `Area.route`; fixture hashes unchanged, Maynard's change). Draw time with 53 residents at zoom 1, still camera (temporary harness, view only, under xvfb in the cloud VM): about 1.8–2.8 ms by day and 2.9–3.6 ms at 21:00; the fixture 1.5 / 1.9 ms on the same harness. Screenshots in `/tmp/shots/` of the cloud workspace (not committed).
- Next: step 6, record runs and hashes (README, M1_PLAYTEST M1-D section) and update ROADMAP, CLAUDE.md, GAME_DESIGN, ARCHITECTURE, WORLD_DATA_MODEL.

## 1a. What part 2 needs

1. **Q-021 first:** the loader loads every record. A spring 1950 scenario should show the two vacant lots (`pc_maynard_s03`, `pc_maynard_s04`) and the "A1" garage, and not No. 63 or its 1957 lot. Decide the rule (recommendation in Q-021) and where it lives (scenario-time filter in the loader is the simple choice; the core must still name no place).
2. **The store's hours as fiction.** The historical layer has the building `bd_oliver_178_store` but no institution, because nothing about its business is documented. Part 2 must add an institution record with `"status": "fictional"` hours and a non-name label ("Store, 178 Oliver St." or similar; never an invented business name). The loader reads institutions only from area files today, so it needs a place for fictional institutions, e.g. scenario records of type `institution` (fiction layer); that is a shape change for `WORLD_DATA_MODEL.md` and a proposal.
3. **Interiors per building type.** Buildings here are `dwelling`, `garage` and `store` (P-035); the only floor plan is for the fixture's `single-family`/`two-family`. New fictional floor plans are needed for `dwelling` (1, 1½ and 2 stories; footprints about 21–34 ft by 22–39 ft) and probably `store`; garages need none. `stories` is whole with `half_story` for 1½.
4. **The scenario** (`data/fiction/scenarios/`): households in dwellings only (not garages), residents named per Q-017, nothing taken from real records (CLAUDE.md rule 7). The map does not say how many households lived in 46·48, 55 57 or 59-61 (F-063); any choice is fiction.
5. **Presentation checks.** The view treats footprints as rectangles (they are) and frames the map from lots and streets; Maynard St. is about 495 ft long, larger than Fixture Street (330 ft), and there are two streets and garages. Look at it running. The fixture banner must not appear. `Area.add_record` keeps only some building fields (no `half_story`, `construction`, `roof`, `porches`, `field_provenance`), and `sim/reports/building_info.gd` reports the record-level status and `stories` only, so a 1½-story house would show as 1 story and a measured (probable) footprint under a verified record: part 2 should decide what the building page shows from the historical record.
6. A person should look at the overlay picture and the measured lots before the geometry is relied on; the "A1"/"J." meaning and porch readings stay as they are (D-066).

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

Run in the cloud on Linux, Godot 4.7.2 stable, on 2026-12-17 at M1-D part 1:

| Command | Result |
|---|---|
| `godot --headless --path game --script res://tests/run_tests.gd` | `151 tests, 2995 checks, 0 failed` (exit 0) |
| `godot --headless --path game --script res://tools/validate_data.gd` | `Data validation: 0 error(s).` (now also loads `historical/areas/maynard_street`) |

Part 1 changed no simulation behaviour and no fixture data, so the reference hashes from M1-C step 8 still stand; they were not rerun in this session: `run_days` `61f098b6…`, `run_decade` `02223baa…` (5388 events), `playtest_week` `bda19f04…` (full values in the README). The self-check was not run (no presentation change).

## 4. Remaining tasks, in order

M1-D (D-069), part 2, in progress. Done and committed: step 1 (scenarios use records valid on their start date, P-038; fictional institutions added by a scenario, P-039), step 2 (fictional floor plans for the mapped types, P-040), step 3 (name pool, P-041; the scenario `maynard_street_spring_1950` with 18 households and 53 residents, player household the Dellows at No. 60, P-042; `--scenario <id>` on run_days, run_decade and playtest_week, which still default to the fixture so the README hashes are unchanged). A Maynard unattended week runs headless: hash `cd4b598f421beb2ef90d547a6e834d5bc62e2ac34e0e99e5343fdce558f7721c` (not yet recorded in the README).

Still to do:
1. ~~Step 4~~ done (P-043 to P-045).
2. ~~Step 5~~ done (P-046, P-047). Was: world_view draws the Maynard area well (Oliver crossing, garages as outbuildings, 1½-story houses, decorations kept off footprints and streets, camera fit, minimap, exits); screenshots checked.
3. Step 6: self-check on Maynard (or both), record the Maynard hash and figures in README and an M1-D section of `docs/M1_PLAYTEST.md`; update ROADMAP, CLAUDE.md current phase, GAME_DESIGN, ARCHITECTURE, WORLD_DATA_MODEL.
4. Derek: confirm or change P-030 to P-042; play the Maynard game.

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
