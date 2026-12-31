# The Neighborhood (working title; folder name `lindensims`)

An original historical neighborhood life-simulation game set in the Linden neighborhood of Malden, Massachusetts, played across the whole decade from 1950 through 1959.

**Version 1.0, "A Year on the Block", released 2026-12-31 ([CHANGELOG.md](CHANGELOG.md)).** You create one main character and their family, move in at No. 62 Maynard St. in April 1950, and live there: work, friends, evenings at home, a year that can be skipped through, with real news of 1950. The street, lots and building exteriors are the real Oliver St. end of Maynard St., Linden, as drawn on the Sanborn fire insurance map corrected to March 1951 (with the changes on the 1957 sheet), entered as sourced historical data under `data/historical/`, each reading with its research status. Every resident, household, interior, job, wage, price, opening hour, gathering and day's weather is invented and labelled so on screen. The fictional Fixture Street stays for tests and development.

## Where to start

| If you want to know... | Read |
|---|---|
| What has been decided and what is still open | [DECISIONS.md](DECISIONS.md) |
| What the game is | [docs/GAME_DESIGN.md](docs/GAME_DESIGN.md) |
| How history gets into the game, and what counts as evidence | [docs/HISTORICAL_RESEARCH_PLAN.md](docs/HISTORICAL_RESEARCH_PLAN.md) |
| Which sources exist and what has been found so far | [docs/research/SOURCES.md](docs/research/SOURCES.md), [docs/research/FINDINGS.md](docs/research/FINDINGS.md), [docs/research/CANDIDATE_BLOCKS.md](docs/research/CANDIDATE_BLOCKS.md) |
| How the world is represented as data | [docs/WORLD_DATA_MODEL.md](docs/WORLD_DATA_MODEL.md) |
| How 1950–1959 passes and how people and places change | [docs/TIME_AND_LIFECYCLE.md](docs/TIME_AND_LIFECYCLE.md) |
| How a year is skipped through, life events and real events | [docs/YEAR.md](docs/YEAR.md) |
| Engine choice and code structure | [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) |
| What has been built and what comes next | [docs/ROADMAP.md](docs/ROADMAP.md), [docs/M1_PLAN.md](docs/M1_PLAN.md), [docs/M1_PLAYTEST.md](docs/M1_PLAYTEST.md) |
| What each version brought | [CHANGELOG.md](CHANGELOG.md); for 1.0 in detail, [docs/RELEASE_M2.md](docs/RELEASE_M2.md) |
| What is in progress right now | [docs/HANDOFF.md](docs/HANDOFF.md) |
| Rules for AI assistants working in this repo | [CLAUDE.md](CLAUDE.md) |

## Layout

```
DECISIONS.md  CLAUDE.md  README.md  CHANGELOG.md
docs/            design and research documents
research/        working copies of source scans (images are not in version control)
data/
  historical/    sourced records about the real Linden: the Maynard St. area (Sanborn sheet 62)
  fiction/       scenarios, timetables and interior floor plans (always fictional)
  tuning/        labeled gameplay numbers
  dev_fixture/   "Fixture Street", a FICTIONAL test street; not real geography
game/            the Godot project
  sim/           simulation core: clock, randomness, state, area, systems, reports, saves
  view/          the main scene: title and creation screens, the street, the home, the cards round them, pages and sheets
  audio/         placeholder music and chimes (generated, original)
  tests/         automated tests and the test runner
  tools/         command-line scripts
tools/           build_app.sh: builds the app; make_audio.py: regenerates the placeholder audio (needs Python, numpy, ffmpeg)
build/           built apps (not in version control)
```

## Running and testing

### Requirements

**Godot 4.7.2 stable**, standard build (not .NET). Nothing else: no add-ons, no other languages.

The commands below assume the executable can be run as `godot`. On macOS that is usually:

```
alias godot="/Applications/Godot.app/Contents/MacOS/Godot"
```

Run every command from the repository root (the folder containing this README).

### The app

`build/The Neighborhood.app` is the game as a Mac app: double-click it, or move it to Applications first. It needs nothing else installed, and it uses the same saved game as the project. It is not in version control; build it with

```
tools/build_app.sh
```

which needs `godot` as above and its export templates (in Godot: Editor > Manage Export Templates). The app is not signed with an Apple developer account, so on another Mac, or after downloading it, macOS will refuse it at first: open System Settings > Privacy & Security and choose "Open Anyway".

### Play from the project

Open `game/project.godot` in the Godot editor and press Play, or run:

```
godot --path game
```

- The game opens on a title screen: **New game**, **Continue** (the saved game, with a picture of it), **Settings**, **How to play** and **Quit**.
- **New game** opens the creation screen: make yourself and your family (or press "Next" twice to take the ready-made ones), and move in at No. 62 on Monday 3 April 1950 at 07:00, on **Maynard St., Malden**, at its Oliver St. end: sixteen houses, eight garages and the store at 178 Oliver St., as drawn on the 1951 Sanborn map, with seventeen invented households besides your own. The clock waits until you do something. A badge always on screen says what comes from the map and that the residents and interiors are invented; click a building and choose "About this house" to see what the record says, how sure each reading is, and its sources and credit line. The store's name is only its description ("Store, 178 Oliver St."); its trade and hours are invented.
- **Fixture Street, for development:** `godot --path game -- --scenario fixture_street_spring_1950` starts the fictional test street instead (five households, seventeen residents, the Fixture Store), with its red "FICTIONAL TEST STREET" badge. A saved game always continues on the street it was saved on.
- **You are one person.** Lower left: your face, what you are doing, your needs, and the household's money. Click it for what you can do.
- **What to do next** is on the card at the upper right, one step at a time, with a "Show me" button that points it out. Nothing is failed or lost by doing something else.
- **How to do it:** walk with the arrow keys, or click the ground to go there; click a person, a house, or a room in your home to see what you can do. It happens at once. **E** does whatever is in front of you.
- **Friends:** neighbors say hello as you pass; stop and talk if you like. Friendships come only from what you do. Friends then come by, help out, ask favors and bring news.
- **People** have interests, hopes and worries. What you learn about someone gives you more to talk about, and asking after a worry sees it through.
- **Going in:** the store, and any house where someone who knows you is at home, is seen from inside while you are there. In a kitchen you may be given a cup of something.
- **Something is always going on:** a "!" on the street is a small thing you can walk over to and take a hand in, or leave alone. Some come back later, and some stories take weeks. Every new game goes differently.
- **At home:** suppers with something told, evenings round the radio, and "For the house", where you choose what to save up for.
- **The year:** leaves turn, it rains, snow piles up and melts, and six times a year the neighbors gather in the street. The weather and the gatherings are invented.
- **Time** is at the upper left. The clock stands still while a menu or page is open, asks before work whether you are going, and slows down when you have nothing left to do. Asleep or at work, press "Skip ahead". **Skip to** passes over time to tomorrow, by a week, or to the next event: your character lives on by themselves meanwhile, it stops when your family needs you, and a page tells what happened.
- **Life goes on:** after a quiet first week people fall ill and recover, lose and find work, court, marry, have babies and move away. In your own family the game asks you first.
- **Real history:** 24 events of 1950 appear as news on their day, marked REAL HISTORY with their source; neighbors talk about them, and a few are felt on the street.
- **Saved games** keep working when the game is updated, whatever has been added since; the save before the last is kept too, in case the last is damaged.
- **The buttons at the lower right** open one thing at a time: Home (it also opens by itself when you come in), Family (what they are doing and what you can ask of them), Neighbors (whom you know), News, This week (the paper about your week), and Menu. Esc or a second press closes it.

| Key or action | What it does |
|---|---|
| Click | Walk there, or see what you can do |
| Space; 1, 2, 3 | Pause or play; play (1 minute a second, less while you walk and more while you eat), fast (10), faster still (60) |
| Arrow keys | Walk that way for as long as they are held; two together walk along the street. Pushing at your own door, or the open store's, goes in. At home, each press goes to the room on that side, and right or down from the living room goes out |
| E, or Enter | Do what is in front of you: talk, answer the door, go in, eat, sleep. In a menu: up and down, then E |
| Drag, or W A S D; two fingers on a trackpad | Look around the street |
| Scroll or pinch; + and - | Come closer or go further away |
| F, or "Back to you" | Bring yourself back to the middle of the view |
| R | Put the view back |
| Esc | Close what is open; otherwise the menu |
| H, F1 | How to play |
| M, N | Music, and the other sounds, on or off |
| F11, F12 | Full screen; save a picture of the screen to the per-user data folder |

- **Settings:** music and sound volume, full screen, text size, names on the street, tips, pause in the background. They are kept in the engine's per-user data folder.
- **Saving:** there is one saved game, in the engine's per-user data folder, replaced each time you save from the menu.

All money in the game is invented for play and is not a historical price, wage or rent. There is no ending yet. The news covers 1950; life on the street carries on after it.

### Run the automated tests

```
godot --headless --path game --script res://tests/run_tests.gd
```

Prints one line per test and a summary (currently `311 tests, 16749 checks, 0 failed`; it takes about fourteen minutes). The process exits with code 0 if all tests pass and 1 if any fail. To run only some test files, add a name filter: `-- save_load`.

### Check the main scene without playing

```
godot --path game -- --self-check
```

Needs a display (on Linux without one: `xvfb-run -a -s "-screen 0 1600x900x24" godot --path game -- --self-check`). It checks the Maynard Street game; add `--scenario fixture_street_spring_1950` to check Fixture Street.

Plays the first morning through real clicks and keys: New game, the creation screen, moving in, the first steps of the story, every panel and building page, saving and loading through the menu (into a scratch folder, by the scenario recorded in the save), settings, help and Large text, a night, and the question about work. It checks that the place badge can be seen in every view, that looking at things changes nothing, that the loaded game is identical, that no sound is played and that nothing is written to the player's folder. Prints `SELF-CHECK  passed` or the problems found, and exits with code 0 only if all is well. It cannot tell you whether the picture looks right.

### Take a screenshot without playing

```
godot --path game -- --screenshot /tmp/street.png --minutes 600
```

Needs a display (on Linux, prefix `xvfb-run`). Starts a new game, runs the given number of game minutes, saves a picture of the window and quits. It shows the Maynard Street game unless `--scenario fixture_street_spring_1950` is given. Options: `--zoom <factor>`; `--look <building id>` (point that building out); `--large-text`; and `--show <name>` to open something first: `title`, `create`, `home`, `family`, `neighbors`, `news`, `week`, `menu`, `settings`, `help`, `you`, `person` or `building` (the player's home). Screenshot runs neither read nor write the player's settings.

### Run three days with nobody playing

```
godot --headless --path game --script res://tools/run_days.gd -- --days 3 --seed 1950
```

Prints the conversations that happened, how neighbors now regard each other, and a state hash. The command-line tools run Fixture Street unless told otherwise, so their reference hashes stay comparable. With seed 1950 and 3 days the hash should be `b53f59b98786e91994c2c1f1c516d9995594410606530fd6c1da858f052097d6` (since M1-E, 2026-12-22). On Maynard Street (`-- --days 3 --seed 1950 --scenario maynard_street_spring_1950`) it should be `5a1cf095380a7d110d3257093dd46142cdeccb9d62474a5752270aaef5bd813a` (since 2026-12-29).

### Run the whole decade headless

```
godot --headless --path game --script res://tools/run_decade.gd -- --seed 1950
```

Advances from 1 January 1950 to the end of 1959 day by day and prints `Events logged: 5388` and a state hash. With seed 1950 the hash should be `24e2dab9d34093b10e14f0aec0cdf5aa4119d606c99173810e911cd69e7f48aa` (since M1-E, 2026-12-22). On Maynard Street (`-- --seed 1950 --scenario maynard_street_spring_1950`) it prints `Events logged: 33156` and the hash `0806262076c57587b742c8a6ada2d0e7818b5d3bd235d12e8050f3f38b272417` (since 2026-12-29; the area's records are those valid on the scenario's start date for the whole run, so No. 63 never appears, P-038). The same seed always gives the same hash.

M2's first stage changed only Maynard Street's hashes (life events, news, holidays); Fixture Street has none of these and its hashes are as they were. M1-E changed every hash. On Fixture Street people do exactly what they did before (checked over a week with three seeds, leaving out the new fields); only the records gained fields: a person's sex, look, role and job, the main character and their day off, and how a conversation went. On Maynard Street the family lives at No. 62, the game starts at 07:00, and the player's household has a main character.

### Measure the first week

```
godot --headless --path game --script res://tools/playtest_week.gd
```

Runs the scenario's first week with nobody giving orders and prints where the time went, how low each need fell, how many conversations there were, and each household's money. With the scenario's own seed (1950) the hash at the end should be `99cf147bfecd5de63f52f8d15551049568668beb17f5c0d514e05cff56344afc` (since M1-E, 2026-12-22). On Maynard Street (`-- --scenario maynard_street_spring_1950`) it should be `2ad12cbe17d1ecc14ff95b293a62d2b1883bffbd059327b3b8d708c0f05b9177` (since 2026-12-29). It also prints the M1-C figures: calls at friendly and other households, sitting out beside a Friend, children playing together, and the week's things to try. Add `-- --scripted` to run the week and a day again with a player bringing meals to a neighbor and inviting one over, and print what changed (its own hash is printed separately; the last line is still the unattended week's). It measures the simulation; it is not a substitute for a person playing.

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
