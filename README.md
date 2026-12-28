# The Neighborhood (working title; folder name `lindensims`)

An original historical neighborhood life-simulation game set in the Linden neighborhood of Malden, Massachusetts, played across the whole decade from 1950 through 1959.

**Status (2026-12-22): the first stage of M2, "A Year on the Block" (D-099), is built and awaits Derek's judgment: skip through 1950, with life events and real news of the year ([docs/YEAR.md](docs/YEAR.md)). M1-E "Your life at 62 Maynard" (D-070) is accepted (D-074): you create one main character and their family and play that one person. M1 is accepted (D-048), the M1-P polish pass is done, and M1-C "Neighbors who matter" is accepted (D-068). M1-D "Maynard Street" (D-069) is built: the game runs on the real Oliver St. end of Maynard St., Linden, as drawn on the Sanborn fire insurance map corrected to March 1951 (with the changes on the 1957 sheet), entered as sourced historical data under `data/historical/`. The street, lots and building exteriors come from that map, each reading with its research status; every resident, household, interior, job, wage and opening hour is invented and labelled so on screen.** The fictional Fixture Street stays for tests and development.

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
  view/          the main scene: title and creation screens, the street, the home, the cards round them, pages and sheets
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
- **New game** opens the creation screen: make yourself and your family (or press "Next" twice to take the ready-made ones), and move in at No. 62 on Monday 3 April 1950 at 07:00, on **Maynard St., Malden**, at its Oliver St. end: sixteen houses, eight garages and the store at 178 Oliver St., as drawn on the 1951 Sanborn map, with seventeen invented households besides your own. The clock waits until you do something. A badge always on screen says what comes from the map and that the residents and interiors are invented; click a building and choose "About this house" to see what the record says, how sure each reading is, and its sources and credit line. The store's name is only its description ("Store, 178 Oliver St."); its trade and hours are invented.
- **Fixture Street, for development:** `godot --path game -- --scenario fixture_street_spring_1950` starts the fictional test street instead (five households, seventeen residents, the Fixture Store), with its red "FICTIONAL TEST STREET" badge. A saved game always continues on the street it was saved on.
- **You are one person.** Lower left: your face, what you are doing, your needs, and the household's money. Click it for what you can do.
- **What to do next** is on the card at the upper right, one step at a time, with a "Show me" button that points it out. Nothing is failed or lost by doing something else.
- **How to do it:** walk with the arrow keys, or click the ground to go there; click a person, a house, or a room in your home to see what you can do. It happens at once. **E** does whatever is in front of you.
- **Friends:** neighbors say hello as you pass; stop and talk if you like. Friendships come only from what you do. Friends then come by, help out, ask favors and bring news.
- **People** have interests, hopes and worries. What you learn about someone gives you more to talk about, and asking after a worry sees it through.
- **At home:** suppers with something told, evenings round the radio, and "For the house", where you choose what to save up for.
- **The year:** leaves turn, snow comes and goes, and six times a year the neighbors gather in the street. The weather and the gatherings are invented.
- **Time** is at the upper left. The clock stands still while a menu or page is open, asks before work whether you are going, and slows down when you have nothing left to do. Asleep or at work, press "Skip ahead". **Skip to** passes over time to tomorrow, by a week, or to the next event: your character lives on by themselves meanwhile, it stops when your family needs you, and a page tells what happened.
- **Life goes on:** after a quiet first week people fall ill and recover, lose and find work, court, marry, have babies and move away. In your own family the game asks you first.
- **Real history:** 24 events of 1950 appear as news on their day, marked REAL HISTORY with their source; neighbors talk about them, and a few are felt on the street.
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

Prints one line per test and a summary (currently `244 tests, 8545 checks, 0 failed`; it takes about five minutes). The process exits with code 0 if all tests pass and 1 if any fail. To run only some test files, add a name filter: `-- save_load`.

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

Prints the conversations that happened, how neighbors now regard each other, and a state hash. The command-line tools run Fixture Street unless told otherwise, so their reference hashes stay comparable. With seed 1950 and 3 days the hash should be `befd8ee994d735d0764dd647f30cc4ce8462906dc4a462b5c12b2d0b964a6825` (since M1-E, 2026-12-22). On Maynard Street (`-- --days 3 --seed 1950 --scenario maynard_street_spring_1950`) it should be `5af83bead7acf8cd92654a22c8a5f606b42a44e57f30f095b673a52f84e79894` (since 2026-12-23).

### Run the whole decade headless

```
godot --headless --path game --script res://tools/run_decade.gd -- --seed 1950
```

Advances from 1 January 1950 to the end of 1959 day by day and prints `Events logged: 5388` and a state hash. With seed 1950 the hash should be `24e2dab9d34093b10e14f0aec0cdf5aa4119d606c99173810e911cd69e7f48aa` (since M1-E, 2026-12-22). On Maynard Street (`-- --seed 1950 --scenario maynard_street_spring_1950`) it prints `Events logged: 33210` and the hash `1efbf582c7277eb9ad15d1742e2c8e1e9c17f27842270d265a94327ec82309cd` (since 2026-12-28; the area's records are those valid on the scenario's start date for the whole run, so No. 63 never appears, P-038). The same seed always gives the same hash.

M2's first stage changed only Maynard Street's hashes (life events, news, holidays); Fixture Street has none of these and its hashes are as they were. M1-E changed every hash. On Fixture Street people do exactly what they did before (checked over a week with three seeds, leaving out the new fields); only the records gained fields: a person's sex, look, role and job, the main character and their day off, and how a conversation went. On Maynard Street the family lives at No. 62, the game starts at 07:00, and the player's household has a main character.

### Measure the first week

```
godot --headless --path game --script res://tools/playtest_week.gd
```

Runs the scenario's first week with nobody giving orders and prints where the time went, how low each need fell, how many conversations there were, and each household's money. With the scenario's own seed (1950) the hash at the end should be `d295cc18bd804e65117dbee2dfca30c5df7658c52a82249ebb88c680b9c976c8` (since M1-E, 2026-12-22). On Maynard Street (`-- --scenario maynard_street_spring_1950`) it should be `18142cab4b4732f1aae9de2918dec5ffff697afdc15a59f733d084ba6e7490a9` (since 2026-12-23). It also prints the M1-C figures: calls at friendly and other households, sitting out beside a Friend, children playing together, and the week's things to try. Add `-- --scripted` to run the week and a day again with a player bringing meals to a neighbor and inviting one over, and print what changed (its own hash is printed separately; the last line is still the unattended week's). It measures the simulation; it is not a substitute for a person playing.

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
