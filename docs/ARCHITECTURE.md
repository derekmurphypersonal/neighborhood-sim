# Architecture

Status: updated 2026-12-17, after M1 was accepted (D-048) and the eight M1-P polish rounds (D-057, D-058, D-059), and with M1-C built (§4, "As built (M1-C)"); M1-D part 1 (the researched Maynard St. area as data, P-034 to P-037) added on 2026-12-17. Confirmed: engine (D-015, pinned at 4.7.2 by D-036), presentation (D-016), separate seeded core (D-017, D-025), JSON data layers (D-020), requirements D-023 to D-029, testing approach (D-031), area and scenario data (D-039), exact saves (D-040). Also confirmed: plain-dictionary records under a no-fractions rule (D-042) and the save-loading contract (D-047). Choices made while building M1-B were proposals P-016 to P-022, now confirmed as D-049 to D-055, and the M1-P look, P-023, is confirmed as D-058; the P-numbers are kept below where they apply. The policy for Godot's `.uid` and `.import` files is D-065 (§5). Sections below say what is built and what is design only. See [DECISIONS.md](../DECISIONS.md).

This document must be kept current: when the structure of the code changes, this file changes in the same commit, and any change of decision is recorded in `DECISIONS.md`.

## 1. Engine *(confirmed, D-015)*

**Godot 4.7.2 stable, standard build, with statically typed GDScript** (D-015, D-036). The project treats untyped declarations as errors.

The evaluation that led here, kept for the record:

| Option | For | Against |
|---|---|---|
| **Godot 4, GDScript** (chosen) | Free and open source. Scenes, scripts and resources are text files, which suits version control and assistant-driven editing. Runs headless. Good 2D, including isometric tile layers and Y-sorting. Fast iteration. | Smaller ecosystem than Unity. GDScript is slower than compiled languages for heavy simulation. Assistants make more API mistakes with Godot 4 than with older engines, so the pinned version's documentation should be consulted rather than assumed. |
| Godot 4, C# | Stronger typing and performance; mature test tooling | A second toolchain; more setup and export friction; no need demonstrated |
| Unity | Largest ecosystem | Licensing uncertainty; more opaque project files; editor-centric workflow |
| Web stack (TypeScript with a 2D library) | Excellent testing and assistant support | No editor for scenes, maps and UI |
| Custom or Rust-based engine | Full control | Far more work before anything is playable |

The risk of the choice is contained by §3: the simulation does not depend on the engine's scene system.

## 2. Presentation *(confirmed, D-016)*

**Isometric 2D.** World geometry is stored in real-world feet, independent of presentation ([WORLD_DATA_MODEL.md §3](WORLD_DATA_MODEL.md)); projection, tiles and pixels belong to the view. The prototype uses a deliberately plain look; final art direction is deferred (Q-008).

Multi-story buildings need a way to show upper-floor dwellings (cutaways or floor switching). M1 should test this on whatever building types the first block turns out to have. As built in M1-B, the player's home is shown as a cutaway of one floor beside the map; upper floors are not shown.

## 3. Structure: simulation core and presentation shell *(confirmed, D-017, D-023, D-029)*

```
┌─────────────────────────────────────────────────────────┐
│ Presentation (Godot scenes)                             │
│ map view · resident sprites · UI panels · input · audio │
└───────────────▲──────────────────────┬──────────────────┘
                │ state + events       │ commands, focus
                │ (read-only)          │
┌───────────────┴──────────────────────▼──────────────────┐
│ Simulation core (plain typed GDScript, no scene nodes)  │
│ clock · mutable state · systems · event log · RNG       │
└───────────────▲─────────────────────────────────────────┘
                │ load / validate (read-only at runtime)
┌───────────────┴─────────────────────────────────────────┐
│ Data (JSON): historical · fiction · tuning · dev_fixture│
└─────────────────────────────────────────────────────────┘
```

Rules:

1. **The core does not reference scene nodes, rendering, input, frame rate or wall-clock time.** It can be created and advanced in a headless run with nothing on screen. The continuous calendar lives here (D-029).
2. **Presentation reads state and listens for events. It affects the simulation only by sending commands** ("resident X: go to place Y and do Z", "set speed", "fast-forward to date D") **and by reporting focus** (which household is the player's, where the player is looking).
3. **One clock.** The core owns the single persistent calendar from 1 January 1950 to 31 December 1959. Presentation asks the core to advance time; it never keeps its own.
4. **Historical data is immutable at runtime** (D-023). It is loaded once, validated, and exposed read-only. All change lives in simulation state, which refers to historical records by ID. Divergence is recorded in state with a reference back to the record's provenance (D-024); see [WORLD_DATA_MODEL.md §8](WORLD_DATA_MODEL.md).
5. **All randomness goes through the core's seeded generators,** one stream per system (D-025). No global random calls in simulation code. Generator state is part of a save.
6. **Systems are plain objects with explicit dependencies,** registered in a fixed order. No general-purpose entity-component framework unless a real need appears.

## 4. Time and detail levels *(confirmed, D-013, D-026, D-027, D-028)*

The model is described in [TIME_AND_LIFECYCLE.md §2–§4](TIME_AND_LIFECYCLE.md). Its consequences for the code:

- **Each system can advance at three levels of detail:** `close` (per minute, per resident), `routine` (per block of hours, from schedules, in aggregate) and `abstract` (per day). A system that has nothing meaningful to do at a level does nothing there.
- **A detail manager in the core assigns each resident and household a level** from the focus reported by presentation and the current speed. During fast-forward everyone is `abstract`. At watching speeds the player's household and those near or interacting with it are `close`; the rest of the neighborhood is `routine`.
- **Hand-off functions** convert a resident's state between levels: raising to `close` produces a concrete position, activity and need values consistent with schedule and recent history; lowering summarizes them. Hand-off uses the seeded generators so it is reproducible.
- **Important events are produced by level-independent rules** and always written to the life-event log, which is what summaries of skipped time are built from.
- **Fast-forward is the abstract level run in a loop** toward a target, with interruption when an event above the importance threshold involves the player's household.
- **Reproducibility is defined over inputs.** Focus changes and time commands are inputs, recorded with their timestamps. Same data, seed and inputs give the same state. Different focus gives small differences; agreement tests (§6) keep those within bounds.
- **Stage it.** M0 built the clock and the abstract level. M1-A added the close level. M1-B gave the abstract level its own day of money (below). The routine level and hand-off arrive in M2, when there is more world than the player can see.

### As built (M1-B, steps 1 to 10)

- **One way of advancing time.** `Simulation.tick()` advances one minute: day-level work if it is midnight (`lifecycle`, then `economy`), then an invited neighbor's evening (`visits`, since M1-C), then conversations (`social`), then for each resident in ID order their needs, their behavior and the economy's count of minutes worked, then the clock. `advance_day_abstract()` runs the same day-level work, then the abstract level's own day of money (`Economy.abstract_day()`), and jumps to the next midnight.
- **Systems** are small scripts of static functions under `sim/systems/`, called in a fixed order: `lifecycle` and `economy` (day level), `social`, `needs`, `behavior`, and `economy` again (minute level). There is no registry or framework.
- **Reports** are read-only scripts under `sim/reports/` (P-021): `week_summary.gd` builds a household's Monday-to-Sunday week from the event log alone (plus who belongs to the household); `building_info.gd` returns what is known about a building as separate parts: documented exterior with its provenance, fictional interior, institution, fictional households; `week_goals.gd` works out a household's "things to try this week" (D-059) from the week's events, household membership and wages, and current relationships, each goal `done`, `on_track`, `open` or `missed` (all settled once the week is over). None changes state, and tests check that.
- **An action** is the one record of what a resident is doing, where, and until when. Timetables, needs, errands, idle choices, player orders and conversations all produce actions. Precedence is player order; then the timetable (sleep, work or school, a fixed household meal such as Sunday dinner); then hunger and rest; then a shopping errand; then fun or company, whichever is lower; then idle (dropping in at an open institution, sitting out front, being at home).
- **Timetables by kind of day** (P-016): each schedule has a `weekday`, `saturday` and `sunday` plan.
- **Rooms and institutions** (P-017). The area may contain institutions: a building with a kind and opening hours for each kind of day. A building may have a fictional interior, assigned by the scenario. Actions name a kind of room (`kitchen`, `bedroom`, `living`), not a particular room. Visitors are put out of an institution when it closes; staff finish their shift.
- **A conversation holds up what it interrupts** (P-018). Being inside an institution, working there, shopping, or going where the player sent someone is taken up again after a talk, with its end moved back by the length of the talk.
- **Money follows behavior** (P-019; `sim/systems/economy.gd`). At close detail a day counts as worked when enough minutes were spent at work; the wage is credited at the next midnight and paid on Friday. Rent is due at the start of each Monday and any shortfall is carried forward. Meals come out of a pantry when the `eat` action finishes; an adult restocks it at the store when it runs low, and the purchase happens when the `shop` action finishes. With an empty pantry a meal is a thin one. Money never goes below zero.
- **The abstract level reckons money from timetables.** On an abstract day everyone whose timetable has them at work that day is credited the wage, and each household pays for a day of groceries. `state.last_abstract_day` records the last such day; wages for a day are settled at midnight only if that day was followed minute by minute, so no day is paid twice. Because of this the two levels agree exactly only on what the calendar drives (birthdays, paydays, rent days) and agree on money only roughly (P-020).
- **Player orders** enter through `Simulation.give_order()`, are validated, queued on the resident, and recorded with their minute in `input_log` (inputs, not state). Orders are `go_home`, `go_to` a building, `talk_to` a person, `enter` an institution, and `use_room` in the player's own home.
- **Walking** follows waypoints from the area: door, front of the house on the street edge, target. Doors and fronts are derived from footprints and the street line when the area is loaded. *(P-046)* Where the start and the end are nearest different streets, `Area.route` adds one waypoint at the corner where the two streets cross (at the curbs on the walker's sides, `Area.corner_between`), so walks follow the streets instead of crossing lots; an outdoor walker's own position is passed as `from_point`. An area with one street never gets a corner, so the fixture's walks are unchanged.
- **`Simulation.trails`** holds where each person walked during the latest tick. It exists only so the view can draw walking smoothly; it is not state, is never saved, and no system reads it.
- **No fractional numbers in state** (D-042).
- **The save contract** (D-040, D-047) is written at the top of `sim/io/save_game.gd`. `SaveGame.to_text(simulation)` gives the whole save as text. `SaveGame.restore(text, world)` is the one call that turns save text back into a simulation; it returns `ok`, `error`, `simulation` and `changed_data`, and never crashes on bad input. A save of any version loads (D-127): `io/save_mender.gd` fills in what is missing and lets go of what no longer exists. `SaveGame.parse(text)` asks only for people and households. `Simulation.from_save(world, saved)` takes only the save's `simulation` part and is the low-level step `restore()` uses. `write_file` and `read_file` report failures as text. Nothing in the core decides where saves are kept; the view's menu uses one file, `user://saved_game.json` (P-022), and tests use a scratch folder under the system temp folder, never the per-user data folder. Positions are whole inches, money whole cents, needs whole units, time whole minutes.

### As built (M1-C)

- **Regard steers choices** (D-060). `WorldState.mutual_regard(a, b)` is the lower of the two regards (0 if never met) and only reads. `Behavior._visit` picks the household to call on with weight `visit_base_weight` plus the caller's best mutual regard with its members (0 to `visit_regard_weight_max`); `Social.street_talk_chance` raises or halves the per-minute chance of a street conversation; `Behavior._sit_out` sometimes sends a person to sit out beside a Friend who is sitting out at their own home (the action keeps the Friend in `other_id`). The thresholds for Friend, Friendly and Unfriendly are tuning values read by the simulation, by `sim/reports/week_goals.gd` (which now takes the tuning as an argument) and by `view/describe.gd`'s `relationship_word`, so they cannot drift apart. Every draw still comes from the seeded `behavior` and `social` streams.
- **Children play together** (D-061). When `Behavior._amusement` sends a child out to play, `_child_to_play_with` looks for a child of another household playing alone at their own front whose household stands Friendly or better with this child's (`households_standing`: the best mutual regard between an adult of each, adults being `adult_min_age` and over) or whom this child counts as a Friend; 60% of the time the child goes there instead (`other_id` names the other child). On arrival `Social.begin_play_together` turns both into `play_together` actions with a common end. These are settled like a conversation by `Social._finish_conversations` (a `conversation` event with `play: true`, regard changed by the same rule, familiarity and history updated); `Needs` gives company as in a talk and fun as in play. If the timetable or a player's order calls one of them away first, `Behavior._give_way` calls `Social.end_play_together`, which settles both for the minutes they had.
- **Household orders and their refusals** (D-062, D-063). `Simulation.order_refusal(person_id, order)` says why an order would be refused, or "", and changes nothing; `give_order` uses it, and the view uses it to grey out menu rows and page buttons and to say why. **Bring meals** (`{"kind": "bring_meals", "household_id"}`): `Economy.bring_meals_refusal` holds the conditions; when the order is taken up `Behavior._from_order` checks them again (logging `order_failed` with reason `meals` if they no longer hold), `Economy.pack_meals` takes the meals out of the pantry into the action's `meals` field, and on arrival at the door `Economy.deliver_meals` puts them in the other household's pantry, raises regard with `WorldState.add_regard` and logs `helped_neighbor`. If the action ended before arriving, the meals would be lost; on the fixture the walk takes under a minute.
- **Invite a neighbor over** (D-063, `sim/systems/visits.gd`). `{"kind": "invite", "other_id"}` is checked by `Visits.invite_refusal` and settled at once by `Visits.invite`, which stores the one pending invitation in `WorldState.invitation` (shape `Records.new_invitation`; saved; a save without it loads with none). `Simulation.tick()` calls `Visits.step` after day-level work and before conversations: at the hour it logs `invitation_declined` (away, asleep, falling-out) or marks the invitation `coming`; `Behavior._give_way` then frees the guest (a talk still plays out first; children's play is settled), and `Behavior._choose` gives them a `be_guest` action in the player's living room for `invite_visit_minutes`. When the guest is inside, `Visits.step` marks it `visiting`, serves one meal from the pantry and logs `guest_arrived`; meanwhile `Needs` gives the guest (`be_guest`) and the household members at home and awake company and fun as in a conversation. At the end `Social.settle_visit` settles an hour's conversation between the guest and each host present, `visit_hosted` is logged and the invitation is cleared. A guest does not answer the host's door. The view's cutaway shows anyone from another household in the home as "(guest)".
- **Weekly goals** (M1-C step 7). `week_goals.gd` has two new goals, `help_neighbor` (a `helped_neighbor` event by the household) and `host_visit` (a `visit_hosted` event with someone at home), and raised thresholds: meet everyone on the street not yet met (all but children too young to play), four days of new faces, every member old enough to talk spending four hours with neighbors, talking with neighbors on five days and with three households, and three Friend pairs. Thresholds remain constants in the report, as gameplay prompts (D-059). It reads ages with `sim/clock`.
- **Measuring the week** (M1-C step 8). `tools/playtest_week.gd` also counts calls at Friendly and other households, sittings-out beside a Friend, children's play together and the week's things to try, and with `-- --scripted` runs the week and a day again with a player bringing meals and inviting a neighbor over, printing the immediate effect of each. Screenshots take `--show visit` and `--show person_menu`.
- **A game's first day** (D-064). `Simulation.new_game` runs `Lifecycle.on_day_start` once when the game starts after midnight; wages and rent are not run.

### As built (M1-E, the simulation half)

- **One person to play** (D-071, P-049, `sim/systems/main_character.gd`). `WorldState.main_character_id` names them; where it is `""` (Fixture Street, older saves) nothing below runs; the view gives such a game one (`adopt()`). `Simulation.give_order` and `order_refusal` hand over to it: `refusal()` gives the reason in words and changes nothing, `give()` settles a talk in progress (`Social.end_talk_early`), and puts the new action in place at once. Nothing waits in `orders`. `Behavior.step` uses its `give_way()` and `choose()` for this person instead of the general ones. `pursue()` runs a "talk to" order each minute, following the other person. Family members who are asked get an ordinary order in their `orders`, carried out by `behavior.gd`.
- **Paths for a walk to anywhere** (`sim/world/footpaths.gd`). `clear_point()` moves a clicked point inside the area and out of buildings; `route()` goes by the curb for long walks and round buildings always (shortest way by the corners of the footprints). Used for the main character only; everyone else walks by `Area.route()`.
- **How a talk goes** (P-050, `Social._settle`). When the main character chose an approach, the other person's change plus `approach_bonus()` counts for both.
- **The family** (P-048, `sim/family.gd`) changes a copy of the loaded world before a game starts. Saves hold the people themselves, so a saved game loads with the scenario's plain world.
- **The story** (P-052, `sim/reports/story.gd`) reads the state, the world and the clock in one pass of the log. Wording and order are data; rules and targets are code. `main_did`, `moved_in` and `asked_family` events exist for it.
- **Playing it without a player.** `tools/story_player.gd` follows the card through real orders; `tools/play_story.gd` reports a week for three families, and the story tests use it for the first days.

### As built (M2, first stage)

- **Once a day**, at midnight, `simulation.gd` calls the economy, then `life.gd`, then `history.gd`. All chance comes from the `life` and `history` random streams.
- **What a day holds** (holidays, storm hours) is worked out from data once a day and kept in `sim.day_info`, which is not state and is not saved.
- **A timetable for the day** comes from `Life.plan_on_the_day()`: the usual one without the work or school that a holiday, the summer or an illness takes away.
- **People who are gone** stay in `state.people`; `sorted_person_ids()` and `sorted_household_ids()` leave them out, and systems loop over those.
- **A skip** is stepped by `play_screen.gd`, some minutes each frame (`SKIP_MS_A_FRAME`), while the street is not redrawn.
- **What goes on** (`goings_on.gd`, D-128) is planned at midnight and stepped each minute after the street's gatherings, from the `goings` stream; `pastimes.gd` gives a chosen action something particular to be, from the `pastimes` stream; `house_calls.gd` says who asks the main character in. State: `state.goings`.
- **Choices** wait in `state.life.choice` and are answered by the order `{"kind": "decide", "option": id}`; `view/life_words.gd` words them.

## 5. Repository layout

As built at M2's first stage (2026-12-22):

```
CLAUDE.md  DECISIONS.md  README.md  .gitignore
docs/                    design and research documents
research/                working copies of source scans (images not in version control)
data/
  historical/            sourced records with provenance (immutable); areas/maynard_street/ is the first;
                           timeline/1950.json: real events of the year
  fiction/
    scenarios/           where and when a game starts, who lives there, which interiors are used
    schedules.json       timetables for weekdays, Saturdays and Sundays
    interiors/           fictional floor plans
    names.json           names for residents; jobs.json: occupations for the player's family
    story/               the main character's first week, and daily suggestions
    life/                everyday happenings; favors friends ask; households who may move in
  tuning/                labeled parameters (daily_life.json, economy.json, life.json)
  dev_fixture/
    areas/fixture_street/   "Fixture Street": fictional placeholder area
game/                    the Godot project (project.godot lives here)
  sim/                   simulation core (no scene nodes)
    clock/               sim_date.gd (calendar arithmetic, ages), sim_clock.gd
    rng/                 sim_rng.gd (seeded streams)
    state/               records.gd (record shapes), world_state.gd
    world/               area.gd (streets, buildings, exits, routes, institutions, interiors), footpaths.gd
    systems/             lifecycle, economy, needs, behavior, social, visits, main_character, life, history, skip
    reports/             week_summary.gd, building_info.gd, week_goals.gd, story.gd, while_away.gd (read-only)
    io/                  data_files, data_validator, world_loader, save_game, save_mender
    family.gd            the player's own family: checked and put into a new game's world
    simulation.gd        owns clock, RNG and state; tick and orders
  view/                  the presentation (see the notes below)
    main.tscn, main.gd   the way through the game: title, creating, saving, menu, settings
    play_screen.gd       one game on screen; pace.gd (the clock's speed), noticer.gd (what is worth saying)
    clock_card, you_card, story_card, talk_card, ask_card, notices, button_row, place_badge
    action_menu.gd       the one menu; action_choices.gd works out what it offers
    side_panel.gd        the frame of family_panel, neighbors_panel and news_panel; sheet.gd the large sheet
    world_view.gd        the street; home_view.gd the home seen from inside
    skip_card            the ways to pass over time, under the clock
    person_page, building_page, week_paper, away_page, news_page, menu_card   what a sheet shows
    describe, people, talk_words, life_words   words about events, people, talks and life's choices
    look, figure_art, portrait, hud_art, text_size, motion, screen_fx   how things look and move
    title_screen, create_family, settings_sheet, help_sheet, tips
    game_settings, saved_game, sounds
    self_check, screenshots, hands   development aids
  audio/                 placeholder music (day and evening), chimes, interface sounds and day/night ambience
  tests/                 run_tests.gd, test_case.gd, test_*.gd
  tools/                 run_decade.gd, run_days.gd, playtest_week.gd, play_story.gd (with story_player.gd, families.gd), validate_data.gd
tools/                   make_audio.py (regenerates placeholder audio; Python, numpy, ffmpeg)
```

Notes:

- **Areas and scenarios (D-039).** `world_loader.gd` takes a scenario name, reads the scenario, then the area it names, the floor plans, schedules and tuning, gives each building the interior the scenario assigns it (refusing a plan not made for that building type), and returns one "world" for the simulation. An area file that declares `"fictional": true` marks the area as a stand-in, and the view shows a banner. A researched area sits under `data/historical/areas/` with the same record shapes; one exists, the Maynard St. area (M1-D part 1), not yet used by any scenario. `load_area()` loads an area alone through the same code, for the validation tool and tests. Area files are not rounded on reading (their feet may have tenths; `Area` turns them into whole inches), and the loader reports a building that names an unknown lot. A test checks that no file in the core mentions a particular place.
- **`data/` sits beside the Godot project,** so research files can be reviewed without the engine. An exported app has a copy inside it, at `res://data`, put there by `tools/build_app.sh` (P-075); `DataFiles.data_root()` knows which of the two it is.
- **Scripts refer to each other with `preload` constants, not `class_name`,** so headless runs do not depend on the editor's import step.
- **The way through the game** (`main.gd`). Title, New game, the creation screen (`create_family.gd`, where the scenario has a main character), a fade, and the game; Continue and Load; the in-game menu; settings (`game_settings.gd`, kept in `user://settings.cfg`), help, full screen, F12 pictures. A game on screen is one `play_screen.gd`, made anew for each game started or loaded; a save made before M1-E and Fixture Street get a main character from `MainCharacter.adopt()`, so there is only one interface. `saved_game.gd` writes and reads the one saved game through `SaveGame.restore()` and keeps a small picture of the street beside it. `sounds.gd` holds all audio.
- **One game on screen** (`play_screen.gd`, P-053, [MAIN_CHARACTER.md §6](MAIN_CHARACTER.md)). It owns the simulation, the street, the home and the cards, ticks the simulation in step with real time, turns clicks (`target_clicked`, `ground_clicked`) into the action menu or a walk, and choices into `give_order()` for the main character. After ticks it brings the cards up to date, reads the new events, and passes on what matters: a talk of the main character's to the talk card, the lines `noticer.gd` finds worth saying to the notices. The simulation knows nothing of this.
- **The clock's speed** (`pace.gd`). It watches after each simulated minute and answers with what to do: stop and ask about work (once a working day), end a skip, or slow down when the main character has run out of things to do. While the action menu, a sheet, the question, settings or help is open, time stands still (`is_held()`) without the speed changing. Tested without a screen in `test_play_view.gd`.
- **The one menu** (`action_choices.gd`, `action_menu.gd`). `menu_for(simulation, kind, id)` gives a title, a line and choices for a person, building, room, the door or yourself; what can be chosen comes from `order_refusal`, and a refused choice is left out or greyed with the simulation's reason. The labels are the ones the story's texts quote; change both together.
- **One panel at a time.** The home, Family, Neighbors and News share a place beside the story card; the week's paper, the menu and the pages are sheets (`sheet.gd`) that stop the clock. When something is open there, `world_view.set_map_rect()` moves the middle of the view into the part of the street still visible. The home opens by itself when the main character comes in and closes when they go out.
- **The street and the home** (`world_view.gd`, `home_view.gd`) draw and report clicks; they decide nothing. Both can point at something for "Show me" (`point_at`, `clear_pointer`). The camera follows the main character until the player looks elsewhere. Decorations are invented, chosen from IDs and never stored in simulation state (P-023, D-058).
- **A person looks the same everywhere:** `figure_art.gd` draws every figure and portrait from the person's record, through `people.gd` in the cards, lists and pages.
- **Words** (`describe.gd`, `talk_words.gd`). In every line about an event the main character is "you". How a talk went is said in words; numbers for regard and needs are only on a person's page.
- **Large text** makes the play screen's cards anew at a larger size (`look.gd`'s `px()`); the sheets of settings and help raise their font sizes in place (`text_size.gd`).
- **Pages** (D-058). `building_page.gd` draws what is known about a building from `sim/reports/building_info.gd` alone, the documented exterior, the invented interior and the invented residents each in its own labelled panel (P-045); `Describe.building_info` is the plain-text form the tests use. `person_page.gd` draws one person from the state and the log. `week_paper.gd` tells the main character's week from the log (`facts()`), then the money at home from `week_summary.gd`. Reading any of them changes nothing; the self-check confirms it. `week_goals.gd` is no longer shown on screen; `playtest_week.gd` still reports it.
- **Audio** (`game/audio/`) is loaded straight from files at run time, so it needs no editor import step. The files are generated by `tools/make_audio.py` and are original placeholders (Q-019). The day and night ambience loops are mixed by `sounds.gd` from the simulation clock's time of day, never from wall-clock time. The music does the same on the Music bus: a day waltz and an evening piece, crossfaded by the clock (evening from about 19:00 to 05:00, and on the title screen), with real time used only to limit how fast the change is heard. Short interface sounds go to the Sounds bus and obey the Sounds toggle and volume: a click on every button (it listens to the scene tree's `node_added` signal, so buttons made later by any screen are covered without those screens knowing about audio), a quiet hover tick on the title buttons, sheet open and close, an order accepted, a door when the main character goes in or out, a flourish for a finished step of the story and a bell for the player's payday. All of it is presentation: it reads simulation state and the event log and changes neither.
- **Maynard Street as the default game** (M1-D, P-043, P-044, P-047; presentation only apart from P-046). `main.gd` starts `DEFAULT_SCENARIO` (`maynard_street_spring_1950`); `--scenario <id>` picks another for a new game, the self-check and screenshots; Continue and Load game load a save with the scenario its file records (`saved_game.gd`). Every on-screen statement of what the place is comes from `Describe.place(area, home_id)`, built from the area's `fictional` flag and its area record (`Area.area_record`: `short_name`, `mapped_from`, `mapped_from_full`, `credit_line`): the badge (`place_badge.gd`, red for a stand-in, teal for a researched area, in every view), the title's subtitle and note (`title_screen.set_place`), the help sheet, the paper's masthead line, the building page's stamp. The street name on screen is the home's street, written out (`Describe.street_of`, `street_long`). `world_view.gd` draws a researched area from its data: streets lay out once (`_plan_streets`: run on only past an exit, curbs, gutters and tracks cut where another roadway crosses), sidewalks, then roadways, then markings; garages as flat-roofed outbuildings and invented driveways (`_plan_drive`); half stories, porches and frame stores from the record's fields through static helpers shared with `building_page.gd` (`wall_height_inches`, `is_garage`, `has_porch`, `is_frame`, `store_wall`, `garage_wall`); street furniture kept off other streets and drives (`_on_a_street`, `_near_drive`). For draw time with 53 residents, which still things are on screen and their depths are worked out per view (`_plan_visible_statics`), figures find their place by binary search, people's changes are looked at only after the simulation ticks, and lit windows flicker one step a second per house. `--look <building id>` centres a screenshot on a building.
- **Godot's `.uid` and `.import` files** *(D-065)*. Godot 4.4 and later write a `.uid` file beside each script, holding the stable resource ID the engine uses to find it when paths change, and a `.import` file beside each imported asset, holding its import settings; the imported results themselves go to `game/.godot/`. The repository has been inconsistent: 17 `.uid` files under `game/view/` were committed with two M1-P rounds, while the other 39 (`sim/`, `tests/`, `tools/`) and all 15 `.import` files under `game/audio/` have never been committed and show as untracked. Decided (D-065): commit every `.uid` file and add new ones in the same commit as their script, so every copy of the repository (Derek's Mac, a cloud copy made from a bundle) agrees on resource IDs and stops showing them as untracked; keep `game/.godot/` ignored, as now. For `.import` files, recommend committing them too rather than ignoring them: they are small text settings files, Godot regenerates the `.godot/` cache from them, and ignoring them would only hide the import settings. The game does not depend on them (audio is loaded straight from the `.ogg` files at run time, and scripts refer to each other by `preload` paths, not UIDs), so either choice leaves behavior and hashes unchanged. Not verified against the Godot 4.7 documentation; check it before confirming. `.gitignore` is unchanged: it already ignores `game/.godot/`.
- **Not yet present:** a routine detail level and hand-off between levels, goals, employers, businesses, more than one interior or institution.

## 6. Testing and validation *(confirmed, D-031)*

**A lightweight in-repository test runner, no add-ons.** Verified on the pinned engine version: Godot provides headless execution of a script (`--headless --script`) and process exit codes; it does not ship a GDScript unit-test framework. The runner is about seventy lines built on those. There are currently 206 tests, making 3926 checks (2026-12-22, M1-E).

- `game/tests/run_tests.gd` finds every `test_*.gd` in `game/tests/`, runs each method whose name starts with `test_` on a fresh instance, prints a report, and exits 0 if all passed or 1 otherwise. A test that makes no checks counts as a failure.
- `game/tests/test_case.gd` is the base class, with `check` and `check_eq`.
- No mocking or fixtures machinery. If the runner starts growing features an established framework already has, evaluate those frameworks and record the choice in `DECISIONS.md`.

Commands are in the [README](../README.md).

| Kind | What it checks | State |
|---|---|---|
| **Data validation** | Layer matches directory; provenance rules; sources registered and not tertiary-only; every historical record and every `field_provenance` block cites a finding logged in `FINDINGS.md`, under the same rules; hypothesis has reasoning; no fictional or placeholder status in `historical/`; fixture declared fictional and free of real place names; tuning values labeled; every scenario loads with valid references, including interior assignments that fit the building type and whole-number money fields; every area under `data/historical/areas/` loads | Built |
| **Historical area tests** | The Maynard St. area loads through the same loader with no errors; every building stands on a known lot and gets a door and front; fractional feet survive loading; no fixture names or IDs; the area states its coordinate reference; every file is historical-layer | Built |
| **Calendar and age tests** | Real weekdays and leap years; every day from 1880 to 1960 round-trips; ages from dates of birth | Built |
| **Randomness tests** | Same seed repeats; different seeds differ; streams are independent | Built |
| **World tests** | Scenario loads; the player's home has a fictional interior; placeholder flag; derived doors and fronts; routes, including turning at the corner between two streets (P-046); a second area works; the core names no particular place | Built |
| **Reproducibility tests** | Same seed gives the same state hash, day by day and minute by minute; stopping and continuing equals running straight through | Built |
| **Save and load tests** | No fractional numbers in state; save, load, save is byte-identical; continuing after a save at thirteen points (with and without orders) matches an uninterrupted run; every record field is in the save and new field values come back exactly; saving mid-shopping, while a talk holds something up, with someone in a room and someone in the store, with wages earned and rent owed, and after abstract days; a week with a save in the middle matches a week straight through; `restore()` returns the simulation or refuses bad, incomplete or wrong-scenario saves without crashing; changed data is reported; file round trip in a scratch folder; file failures are reported | Built |
| **Detail agreement** | What the calendar drives (birthdays, paydays) falls on the same days in minute-by-minute and day-by-day runs; household money at the two levels agrees to within a quarter of four weeks' income (P-020); days run abstractly are not paid twice | Built for the two levels that exist |
| **Daily life tests** | Everyone home asleep at night; workers and pupils away on weekdays only; Saturday and Sunday differ; the store is staffed and visited; people look after themselves; needs are met in the right places; fun falls and is restored; neighbors meet and relationships change | Built |
| **Places tests** | Interior rooms lie inside the building; people use the right room; the player can send someone to a room; institution hours; going into an institution; a closed one turns people away; visitors leave at closing; an interrupted action resumes after a conversation; the new state survives a save | Built |
| **Economy tests** | Wages paid on Friday for days worked; a day kept home earns nothing; other income is paid without work; rent on Monday and shortfall carried forward; meals come out of the pantry; a low pantry sends someone to the store; shopping buys only what can be afforded; money is never negative and always whole | Built |
| **Week summary tests** | A week runs Monday to Sunday; the summary counts only the log; it accounts for every cent; it survives save and load | Built |
| **Week goals tests** | A fresh week has everything still to do; a hand-built log ticks each goal (and misses the two that can fail); a household without wages has no work goal; goals from a played week are in a fixed order, settled, within their targets, and evaluating them changes nothing | Built |
| **Building information tests** | A placeholder building documents nothing; a building without an interior says so; the store is reported with its own status; a sourced building keeps its provenance; the text for a placeholder claims nothing; looking changes nothing | Built |
| **Order tests** | Only the player's household takes orders; go-to and talk-to work; orders change the outcome | Built |
| **Family tests** | The default family is sound; every kind of problem is named; ages are exact and no birthday is near the start; a family of one can live; the shared world is not altered; a created family is saved exactly; older saves load; jobs are validated | Built |
| **Main character tests** | Only they take orders, at once; an order ends and settles a talk; walks end outside buildings and pass through none; left alone they stay put, eat, sleep and go to work; days off; refusals say why; someone who moves is followed; approaches; asking the family; very hungry people stop talking; saving in the middle of each order | Built |
| **Story tests** | The first card; steps suit three different families; an idle player always has a card that can be followed; the first two days can be played by following it; each rule; suggestions after the chapter; the data is validated | Built |
| **Immutability test** | Every file under `data/` is byte-identical after running | Built |
| **Play screen tests** | The menus use the story's words and give the simulation's own reasons, through a day; strangers cannot be invited; a talk is told without numbers; the clock slows, skips and asks about work once; only what matters to you is noticed; the paper counts the week from the log | Built (`test_play_view.gd`) |
| **Presentation** | `-- --self-check` plays the first morning with real clicks and keys sent through the window: New game, the creation screen, moving in, the story's first steps, every button and panel, every building's page, saving and loading through the menu, settings, help and Large text, a night skipped, and the question about work. It confirms that the place badge is on screen in every view, that looking changes nothing in the simulation, that the loaded state is identical, and that no sound is played and nothing is written to the player's folder. Then a person looks at screenshots. | Built |

Still to add: checks on validity intervals, and on IDs resolving between records beyond a building's lot (for example a lot's `street_id`).

## 7. Dependencies

Default answer to a new dependency is no (D-007). Accepted so far: the engine only. (`tools/make_audio.py` uses Python, numpy and ffmpeg, but only to regenerate the placeholder audio files, which are committed; nothing needs it to run or test the game.) Anything else, including a test framework, needs an entry in `DECISIONS.md` saying what it replaces and why it is worth it.

## 8. Performance stance

Neighborhood scale means tens to low hundreds of residents. Write clear code first and measure before optimizing. Detail levels (§4) are a confirmed design requirement, not a speculative optimization: they are what makes a continuous decade with fast-forward possible, and they keep cost tied to what the player is looking at. The decade test's run time is the early warning.

## 9. Architecture documentation requirements

- This file describes the structure as it is, not as it was hoped to be.
- `game/sim/README.md` states each directory's responsibility and what it may depend on. Update it when a directory is added.
- A new system is added to the systems table in [GAME_DESIGN.md §5](GAME_DESIGN.md) with what the player experiences from it, and states what it does at each detail level.
- Decisions with lasting consequences get a `DECISIONS.md` entry, not only a code comment.
