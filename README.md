# The Neighborhood (working title; folder name `lindensims`)

An original historical neighborhood life-simulation game set in the Linden neighborhood of Malden, Massachusetts, played across the whole decade from 1950 through 1959.

**Status (2026-12-18): M1 is accepted (D-048), the M1-P polish pass is done, and M1-C "Neighbors who matter" is accepted (D-068). M1-D "Maynard Street" (D-069) is built and awaits Derek's judgment: the game now runs on the real Oliver St. end of Maynard St., Linden, as drawn on the Sanborn fire insurance map corrected to March 1951 (with the changes on the 1957 sheet), entered as sourced historical data under `data/historical/`. The street, lots and building exteriors come from that map, each reading with its research status; every resident, household, interior, job, wage and opening hour is invented and labelled so on screen.** The fictional Fixture Street stays for tests and development.

## Where to start

| If you want to know... | Read |
|---|---|
| What has been decided and what is still open | [DECISIONS.md](DECISIONS.md) |
| What the game is | [docs/GAME_DESIGN.md](docs/GAME_DESIGN.md) |
| How history gets into the game, and what counts as evidence | [docs/HISTORICAL_RESEARCH_PLAN.md](docs/HISTORICAL_RESEARCH_PLAN.md) |
| Which sources exist and what has been found so far | [docs/research/SOURCES.md](docs/research/SOURCES.md), [docs/research/FINDINGS.md](docs/research/FINDINGS.md), [docs/research/CANDIDATE_BLOCKS.md](docs/research/CANDIDATE_BLOCKS.md) |
| How the world is represented as data | [docs/WORLD_DATA_MODEL.md](docs/WORLD_DATA_MODEL.md) |
| How 1950–1959 passes and how people and places change | [docs/TIME_AND_LIFECYCLE.md](docs/TIME_AND_LIFECYCLE.md) |
| Engine choice and code structure | [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) |
| What has been built and what comes next | [docs/ROADMAP.md](docs/ROADMAP.md), [docs/M1_PLAN.md](docs/M1_PLAN.md), [docs/M1_PLAYTEST.md](docs/M1_PLAYTEST.md) |
| What is in progress right now | [docs/HANDOFF.md](docs/HANDOFF.md) |
| Rules for AI assistants working in this repo | [CLAUDE.md](CLAUDE.md) |

## Layout

```
DECISIONS.md  CLAUDE.md  README.md
docs/            design and research documents
research/        working copies of source scans (images are not in version control)
data/
  historical/    sourced records about the real Linden: the Maynard St. area (Sanborn sheet 62)
  fiction/       scenarios, timetables and interior floor plans (always fictional)
  tuning/        labeled gameplay numbers
  dev_fixture/   "Fixture Street", a FICTIONAL test street; not real geography
game/            the Godot project
  sim/           simulation core: clock, randomness, state, area, systems, reports, saves
  view/          the main scene: title screen, isometric street, home cutaway, panel, feed, pages and sheets
  audio/         placeholder music and chimes (generated, original)
  tests/         automated tests and the test runner
  tools/         command-line scripts
tools/           make_audio.py: regenerates the placeholder audio (needs Python, numpy, ffmpeg)
```

## Running and testing

### Requirements

**Godot 4.7.2 stable**, standard build (not .NET). Nothing else: no add-ons, no other languages.

The commands below assume the executable can be run as `godot`. On macOS that is usually:

```
alias godot="/Applications/Godot.app/Contents/MacOS/Godot"
```

Run every command from the repository root (the folder containing this README).

### Play

Open `game/project.godot` in the Godot editor and press Play, or run:

```
godot --path game
```

- The game opens on a title screen: **New game**, **Continue** (the saved game, with a picture of it), **Settings**, **How to play** and **Quit**.
- A new game starts on Monday 3 April 1950 at 07:00 on **Maynard St., Malden**, at its Oliver St. end: sixteen houses, eight garages and the store at 178 Oliver St., as drawn on the 1951 Sanborn map, with eighteen invented households and fifty-three invented residents. You play Helen Dellow, who has just moved in at No. 62 with her family (M1-E, D-070 to D-073: playing one person is built in the simulation; the screens for creating the family and for playing one person are being built, so parts of the description below still speak of choosing among the family). A badge always on screen says what comes from the map and that the residents and interiors are invented; right-click a building to see what the record says, how sure each reading is, and its sources and credit line. The store's name on screen is only its description ("Store, 178 Oliver St."); its trade and hours are invented.
- **Fixture Street, for development:** `godot --path game -- --scenario fixture_street_spring_1950` starts the fictional test street instead (five households, seventeen residents, the Fixture Store), with its red "FICTIONAL TEST STREET" badge. A saved game always continues on the street it was saved on.
- **How to play** (H or F1, also in the top bar, the menu and the title screen) lists every control. In short:

| Key or action | What it does |
|---|---|
| Click | Pick a family member, then a neighbor (to talk), a house (to visit) or a room in the home cutaway |
| Right-click | Read about a building; on a person: Talk, Follow, About |
| Space; 1, 2, 3 | Pause or carry on; speed of 1 minute, 10 minutes or 1 hour a second |
| Scroll or pinch; + and - | Zoom |
| Drag, arrows or W A S D; two fingers on a trackpad | Look around the street |
| R | Put the view back |
| V | Postcard view: panels away, the street fills the screen |
| F, or double-click a person | Follow the selected person |
| Tab, Shift+Tab | Next or previous family member |
| L | Labels on the street: everyone, your household, only on hover |
| Esc | Menu: save, load, settings, how to play, main menu |
| M, N | Music, and the other sounds, on or off |
| F11, F12 | Full screen; save a picture of the screen to the per-user data folder |

- **Your household** is the tabs at the top right; the card shows the selected person's mood, activity and needs (fed, rested, company, fun). The panel also shows household money (cash, pantry, rent due Monday, wages paid Friday for days worked, this week's money in and out) and how the selected person and each neighbor regard one another.
- **Inside your home:** a cutaway shows your home's rooms, furniture and who is in each. The layout is invented and labelled as such. Click a room to send the selected person there.
- **Things to try this week:** a card of seven suggestions that tick themselves off; a new set comes each Monday. No score.
- **What has happened:** the feed, newest first, with filters (all, your household, money, neighbors). Click a line to see where it happened. Story cards announce first meetings, new friends, falling-outs, birthdays and payday for your household.
- **The week's paper** opens at each week's end, made from the event log; from week 2 it compares with the week before.
- **Settings:** music and sound volume, full screen, text size, street labels, mini-map, tips, pause in the background. They are kept in the engine's per-user data folder.
- **Saving:** there is one saved game, in the engine's per-user data folder, replaced each time you save from the menu.

All money in the game is invented for play and is not a historical price, wage or rent. There is no ending yet: the game is built and tuned for one week, though it carries on after it.

### Run the automated tests

```
godot --headless --path game --script res://tests/run_tests.gd
```

Prints one line per test and a summary (currently `206 tests, 3926 checks, 0 failed`; it takes about four minutes). The process exits with code 0 if all tests pass and 1 if any fail. To run only some test files, add a name filter: `-- save_load`.

### Check the main scene without playing

```
godot --path game -- --self-check
```

Run it with a display (on Linux without one: `xvfb-run godot --path game -- --self-check`). It checks the Maynard Street game; add `--scenario fixture_street_spring_1950` to check Fixture Street. Since the M1-P polish rounds it checks things that need drawing, such as the saved game's picture and panel layout, so with `--headless` it reports problems that are not real (seen 2026-12-17).

Loads the main scene, confirms the music, chimes, interface sounds and ambience loaded, gives one order, runs a day and a half through the same path as play (bubbles, notices and all), opens every building page, person pages and the week's paper, checks that the place badge says what the area data says (and on Maynard Street that every building shows its record and the credit line), tries the postcard view and the folding cards, runs on into week 3 to check the paper's week-on-week comparison, saves and loads through the menu's own code into a scratch folder (loading by the scenario recorded in the save) and confirms the state is identical, and prints `SELF-CHECK  passed` or the problems found. It never writes the player's settings, tips, save picture or screenshots. Exits with code 0 only if all is well. It cannot tell you whether the picture looks right or the music sounds right.

### Take a screenshot without playing

```
godot --path game -- --screenshot /tmp/street.png --minutes 600
```

Needs a display (on Linux, prefix `xvfb-run`). Starts a new game, runs the given number of game minutes, saves a picture of the window and quits. It shows the Maynard Street game unless `--scenario fixture_street_spring_1950` is given. Options: `--zoom <factor>`; `--look <building id>` (put that building in the middle of the map); `--large-text`; `--feed <all|household|money|neighbors>`; and `--show <name>` to open something first, where the name is one of `title`, `welcome`, `menu`, `settings`, `help`, `week`, `building` (the player's home), `store`, `neighbor`, `person`, `member`, `story`, `tip`, `paused`, `banner`, `leave`, `postcard`, `folded`, `visit` (the selected member invites the neighbor they know best and the screenshot is taken as the guest arrives) and `person_menu` (the person menu over a neighbor out on the street). Screenshot runs neither read nor write the player's settings.

### Run three days with nobody playing

```
godot --headless --path game --script res://tools/run_days.gd -- --days 3 --seed 1950
```

Prints the conversations that happened, how neighbors now regard each other, and a state hash. The command-line tools run Fixture Street unless told otherwise, so their reference hashes stay comparable. With seed 1950 and 3 days the hash should be `befd8ee994d735d0764dd647f30cc4ce8462906dc4a462b5c12b2d0b964a6825` (since M1-E, 2026-12-22). On Maynard Street (`-- --days 3 --seed 1950 --scenario maynard_street_spring_1950`) it should be `51b416f252a9c185654ec311624280573cc5122c07a10cc0b46a4995e4c3df87` (since M1-E, 2026-12-22).

### Run the whole decade headless

```
godot --headless --path game --script res://tools/run_decade.gd -- --seed 1950
```

Advances from 1 January 1950 to the end of 1959 day by day and prints `Events logged: 5388` and a state hash. With seed 1950 the hash should be `24e2dab9d34093b10e14f0aec0cdf5aa4119d606c99173810e911cd69e7f48aa` (since M1-E, 2026-12-22). On Maynard Street (`-- --seed 1950 --scenario maynard_street_spring_1950`) it prints `Events logged: 19314` and the hash `aac710bfdbb2985de7da6d89527e174396b22980cc322b7c4b7f417560f12842` (since M1-E, 2026-12-22; the area's records are those valid on the scenario's start date for the whole run, so No. 63 never appears, P-038). The same seed always gives the same hash.

M1-E changed every hash. On Fixture Street people do exactly what they did before (checked over a week with three seeds, leaving out the new fields); only the records gained fields: a person's sex, look, role and job, the main character and their day off, and how a conversation went. On Maynard Street the family lives at No. 62, the game starts at 07:00, and the player's household has a main character.

### Measure the first week

```
godot --headless --path game --script res://tools/playtest_week.gd
```

Runs the scenario's first week with nobody giving orders and prints where the time went, how low each need fell, how many conversations there were, and each household's money. With the scenario's own seed (1950) the hash at the end should be `d295cc18bd804e65117dbee2dfca30c5df7658c52a82249ebb88c680b9c976c8` (since M1-E, 2026-12-22). On Maynard Street (`-- --scenario maynard_street_spring_1950`) it should be `e430acb658f730ebfeba0b9bf36242dcd237dafa76e531d18087500a5cb9f4eb` (since M1-E, 2026-12-22). It also prints the M1-C figures: calls at friendly and other households, sitting out beside a Friend, children playing together, and the week's things to try. Add `-- --scripted` to run the week and a day again with a player bringing meals to a neighbor and inviting one over, and print what changed (its own hash is printed separately; the last line is still the unattended week's). It measures the simulation; it is not a substitute for a person playing.

### Play the story without a player

```
godot --headless --path game --script res://tools/play_story.gd
```

Follows the story card (`docs/MAIN_CHARACTER.md` §5) for eight days with three families (the Dellows, one person alone without a job, an older pair), through the same orders a player gives, and prints when each step was offered, could first be done and was done, and anything the card asked for that was refused. Exits with code 1 if anything was. Add `-- --words` to read each card as it comes up; also `--seed`, `--days`, `--scenario`. Takes about two minutes.

### Validate the data files

```
godot --headless --path game --script res://tools/validate_data.gd
```

Checks every file under `data/` against the provenance and layer rules and that each scenario loads. Exits with code 1 if there are errors.

### Adding a test

Create `game/tests/test_<topic>.gd` that begins with `extends "res://tests/test_case.gd"`, and add methods whose names start with `test_`. Use `check(condition, message)` and `check_eq(actual, expected, message)`. The runner finds the file automatically.

## Working with more than one assistant

Claude is the primary implementer; ChatGPT acts as a product, design and research partner. The documents above are the shared memory between sessions and assistants. Anything agreed in a chat that is not written into `DECISIONS.md` or the relevant doc should be treated as not yet agreed.

When handing context to another assistant, give it `DECISIONS.md` first, then the document for the topic under discussion.
