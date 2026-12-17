# The Neighborhood (working title; folder name `lindensims`)

An original historical neighborhood life-simulation game set in the Linden neighborhood of Malden, Massachusetts, played across the whole decade from 1950 through 1959.

**Status (2026-12-17): M1, "A Week on the Block", is accepted (D-048) and its M1-B choices are confirmed (D-049 to D-055). A polish pass, M1-P (D-057, D-058, D-059), was done in eight rounds: title screen, settings, a redrawn street, a richer panel, a weekly paper, things to try each week, person and building pages, and more. The next milestone, M1-C "Neighbors who matter", is approved by Derek in outline; its design proposals are being written and await his confirmation.** Everything still runs on the fictional Fixture Street. No real Linden geography is in the game yet. The first real area will be the Oliver Street end of Maynard Street, once its map readings are confirmed.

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
  historical/    sourced records about the real Linden (empty: nothing verified yet)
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
- A new game starts on Monday 3 April 1950 at 06:00 on the fictional test street: five households, seventeen residents and one shop, the Fixture Store. A badge on screen says the street is not a real place.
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

Prints one line per test and a summary (currently `112 tests, 2246 checks, 0 failed`). The process exits with code 0 if all tests pass and 1 if any fail. To run only some test files, add a name filter: `-- save_load`.

### Check the main scene without playing

```
godot --path game -- --self-check
```

Run it with a display (on Linux without one: `xvfb-run godot --path game -- --self-check`). Since the M1-P polish rounds it checks things that need drawing, such as the saved game's picture and panel layout, so with `--headless` it reports problems that are not real (seen 2026-12-17).

Loads the main scene, confirms the music, chimes, interface sounds and ambience loaded, gives one order, runs a day and a half through the same path as play (bubbles, notices and all), opens every building page, person pages and the week's paper, tries the postcard view and the folding cards, runs on into week 3 to check the paper's week-on-week comparison, saves and loads through the menu's own code into a scratch folder and confirms the state is identical, and prints `SELF-CHECK  passed` or the problems found. It never writes the player's settings, tips, save picture or screenshots. Exits with code 0 only if all is well. It cannot tell you whether the picture looks right or the music sounds right.

### Take a screenshot without playing

```
godot --path game -- --screenshot /tmp/street.png --minutes 600
```

Needs a display (on Linux, prefix `xvfb-run`). Starts a new game, runs the given number of game minutes, saves a picture of the window and quits. Options: `--zoom <factor>`; `--large-text`; `--feed <all|household|money|neighbors>`; and `--show <name>` to open something first, where the name is one of `title`, `welcome`, `menu`, `settings`, `help`, `week`, `building`, `store`, `neighbor`, `person`, `member`, `story`, `tip`, `paused`, `banner`, `leave`, `postcard`, `folded`. Screenshot runs neither read nor write the player's settings.

### Run three days with nobody playing

```
godot --headless --path game --script res://tools/run_days.gd -- --days 3 --seed 1950
```

Prints the conversations that happened, how neighbors now regard each other, and a state hash. With seed 1950 and 3 days the hash should be `609012b31177b5e61809d25fd118507f1cc5fb658eb55d7ac31fc58458e494b5`.

### Run the whole decade headless

```
godot --headless --path game --script res://tools/run_decade.gd -- --seed 1950
```

Advances from 1 January 1950 to the end of 1959 day by day and prints `Events logged: 5388` and a state hash. With seed 1950 the hash should be `9d475ec1085756455fbc51a0322e45d9fca9fc497ca07a744adf06b2506014bb`. The same seed always gives the same hash.

### Measure the first week

```
godot --headless --path game --script res://tools/playtest_week.gd
```

Runs the scenario's first week with nobody giving orders and prints where the time went, how low each need fell, how many conversations there were, and each household's money. With the scenario's own seed (1950) the hash at the end should be `109ad66bc899bdf3db4356d62c3913b40abf64999e34050c683832868f176911`. It measures the simulation; it is not a substitute for a person playing.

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
