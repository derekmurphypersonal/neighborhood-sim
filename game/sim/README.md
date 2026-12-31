# game/sim — simulation core

Plain typed GDScript with no scene nodes, rendering, input or wall-clock time (D-017, D-029). Everything here can run headless.

| Directory | Responsibility | May depend on |
|---|---|---|
| `clock/` | Calendar arithmetic and the single persistent clock | nothing |
| `rng/` | Seeded random streams | nothing |
| `state/` | Record shapes (`records.gd`) and mutable state (`world_state.gd`) | nothing |
| `world/` | The static area: streets, buildings, exits, routes, institutions and their hours, fictional interiors; `footpaths.gd`, ways on foot to any point for the main character | `clock/` (for the kind of day, to check opening hours) |
| `io/` | Reading and validating data; building a world from a scenario, including the interiors it assigns; saves (load only through `SaveGame.restore()`; `save_mender` makes a save of any age fit, D-127) | `clock/`, `state/`, `world/` |
| `systems/` | Rules, as static functions called by `simulation.gd`: `lifecycle`, `economy` (day level, and the abstract level's day of money); `visits` (an invited neighbor's evening, D-063), `social`, `needs`, `life` (what happens in people's lives), `confidences` (what neighbors care about and what is known of it), `family_life` (evenings at home), `household_things` (what is saved for and bought), `street_events` (gatherings), `goings_on` (incidents, surprises and stories in steps), `pastimes` (what people are busy with), `house_calls` (going into other people's homes), `weather` (the game's own rain and snow, worked out from the seed and not stored), `friends` (what the main character's friends do of their own accord), `history` (real events reaching the street), `skip` (passing over time), `behavior`, `economy` (minute level); `main_character` (the one person the player plays: orders, refusals, what they do left alone; D-071), used by `behavior` | `clock/`, `state/`, `world/` |
| `reports/` | Read-only accounts for the player: `week_summary.gd` (a household's week, from the event log alone), `while_away.gd` (a stretch of time passed over), `building_info.gd` (documented exterior, fictional interior, institution and fictional households, kept apart) and `week_goals.gd` (a household's things to try this week, D-059; prompts only, no state or rewards) and `story.gd` (the main character's next step, P-052; wording in `data/fiction/story/`). They change nothing (P-021). | `clock/`, `state/` (constants), `systems/economy.gd` (which day a week starts); they are handed the simulation or its state |
| `family.gd` | Checks the family the player creates and puts it into a copy of the world for a new game (P-048) | `clock/` |
| `simulation.gd` | Owns clock, RNG and state; `tick()`; player orders; save and restore | all of the above |

Rules:

- Scripts refer to each other with `preload` constants, not `class_name`.
- No fractional numbers in state; record shapes are defined only in `state/records.gd`.
- No file here names a particular place. Which world runs comes from the scenario.
- All randomness comes from `rng/`; all time from the clock.

Not built yet: a routine detail level, resident goals, employers, businesses.
