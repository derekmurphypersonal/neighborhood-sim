# Decisions

This is the single record of what is settled on this project. It has four parts: **Confirmed** decisions (do not change without Derek's say-so), **Proposals** and what became of them, **Open questions**, and a **Change log**.

Rules for this file:

- Any change to an architectural or design decision must be recorded here in the same change that alters code or docs.
- Never edit or delete a confirmed decision in place. Add a new entry that supersedes it and mark the old one `Superseded by D-xxx`.
- A proposal becomes confirmed only when Derek says so. It then gets a new D-number; the proposal row stays, pointing to it.
- Each entry has an ID, a date and a source. Longer reasoning lives in the linked doc.

Last updated: 2026-12-31 (version 1.0; P-070 to P-074 confirmed as D-129 to D-133; P-075 open)

## Confirmed

### From the project brief

| ID | Date | Decision | Source |
|---|---|---|---|
| D-001 | 2026-11-13 | The game is set in the Linden neighborhood of Malden, Massachusetts, in the 1950s. | Project brief |
| D-002 | 2026-11-13 | Gameplay progresses through the entire decade, 1950–1959, and the neighborhood evolves over that period. Time progression is foundational to the architecture, not an add-on. | Project brief |
| D-003 | 2026-11-13 | The game is original, not a clone of The Sims, but its playability and style are in a similar vein: open neighborhood, direct interaction with residents and places, everyday-life focus. | Project brief |
| D-004 | 2026-11-13 | Historical authenticity informs the world; gameplay and emergent storytelling take priority when the two conflict. | Project brief |
| D-005 | 2026-11-13 | No invented historical streets, buildings, businesses or demographic statistics. Verified fact, hypothesis and fictional game content must always be distinguishable. | Project brief |
| D-006 | 2026-11-13 | Residents are fictional, informed by documented historical patterns. The game does not recreate identifiable historical individuals. | Project brief |
| D-007 | 2026-11-13 | Build incrementally: a small, coherent, playable prototype comes before broad simulation systems. Avoid premature optimization, unnecessary dependencies and overengineering. | Project brief |
| D-008 | 2026-11-13 | Claude Code is the primary implementation environment. ChatGPT is a complementary product, design, research and review partner. Project documentation is the shared record between them. | Project brief |
| D-009 | 2026-11-13 | Pre-production comes first: design document, research plan, data model, time model, decision record and first prototype milestone are established before game code. | Project brief |

### From Derek, after the first documentation pass

| ID | Date | Decision | Source |
|---|---|---|---|
| D-010 | 2026-11-13 | The game may use documented business names. Proprietors and staff remain fictional (D-006). Resolves Q-003. | Derek |
| D-011 | 2026-11-13 | The repository will be hosted under Derek's personal GitHub account, `derekmurphypersonal`. It must not touch the `iuvonauts` organization, and the iuvo repository template does not apply to it. Resolves Q-010. | Derek |
| D-012 | 2026-11-13 | For now, research uses online and digital sources only. Where a source would need an in-person visit, find a suitable online or digital alternative; if none exists, record the gap rather than plan a visit. Resolves Q-012. | Derek |

### From the initial design review

| ID | Date | Decision | Source |
|---|---|---|---|
| D-013 | 2026-11-13 | **Continuous time.** The game runs on one continuous calendar from 1 January 1950 through 31 December 1959. The player can pause, adjust simulation speed and fast-forward. There is no mandatory seasonal chapter structure. Important events continue to resolve during fast-forward. Summaries can tell the player what happened during periods they skipped. The calendar is persistent: skipping time never resets or disconnects the world. Replaces the seasonal-chapter structure originally proposed as P-004. Detail: [TIME_AND_LIFECYCLE.md](docs/TIME_AND_LIFECYCLE.md). | Derek (design review) |
| D-014 | 2026-11-13 | *(Directing individual members superseded by D-071.)* **Household-focused gameplay.** The player adopts and controls one household and can direct its individual members. Other households operate autonomously. Other residents have independent routines, goals, finances, relationships and life events. Household switching is deferred until after the first playable milestone. From P-006. Detail: [GAME_DESIGN.md §3](docs/GAME_DESIGN.md). | Derek (design review) |
| D-015 | 2026-11-13 | **Engine:** Godot 4, latest stable 4.x, using statically typed GDScript. From P-001. The exact version is pinned here when code begins. | Design review |
| D-016 | 2026-11-13 | **Presentation:** isometric 2D, with world geometry stored independently of presentation using real-world measurements. From P-002. | Design review |
| D-017 | 2026-11-13 | **Separate simulation core,** independent of rendering and scenes, supporting reproducible simulation using explicit random seeds. From P-003. | Design review |
| D-018 | 2026-11-13 | **Three categories of historical content:** fixed, anchored and free. From P-007. Whether anchored content may actually diverge in play remains open (Q-005). | Design review |
| D-019 | 2026-11-13 | **Mandatory historical provenance** for historical records. From P-008. | Design review |
| D-020 | 2026-11-13 | **JSON world data,** separated into historical, fictional, tuning and development fixture content. From P-009. | Design review |
| D-021 | 2026-11-13 | **The first playable milestone remains "A Week on the Block".** From P-011. Implementation of it has not been authorized yet. | Design review |
| D-022 | 2026-11-13 | **Fictional development fixtures** are used until the actual Linden geography and buildings are sufficiently documented. From P-012. | Design review |

### Architectural requirements from the initial design review

| ID | Date | Requirement | Source |
|---|---|---|---|
| D-023 | 2026-11-13 | Separate immutable historical identity from mutable simulation state. | Design review |
| D-024 | 2026-11-13 | Preserve source provenance when player actions cause historical divergence. | Design review |
| D-025 | 2026-11-13 | Support reproducible simulations through seeded randomness. | Design review |
| D-026 | 2026-11-13 | Simulate distant residents and households at an appropriate abstraction level. | Design review |
| D-027 | 2026-11-13 | Allow more detailed simulation when the player interacts with nearby residents. | Design review |
| D-028 | 2026-11-13 | Avoid simulating every movement and conversation across the entire neighborhood. | Design review |
| D-029 | 2026-11-13 | The continuous calendar works independently of rendering and presentation. | Design review |

### From the second design review

| ID | Date | Decision | Source |
|---|---|---|---|
| D-030 | 2026-11-13 | **Date-of-birth-based aging.** Each resident has a date of birth, and age is calculated against the current simulation date. Birthdays and meaningful life-stage transitions are supported, without elaborate biological simulation. From P-005 rev. 1. | Derek |
| D-031 | 2026-11-13 | **Lightweight in-repository test runner** using Godot's built-in capabilities. No GUT or other dependency at this stage. The approach is to be verified against the pinned Godot version. From P-010 rev. 1. Verified on Godot 4.7.2 on 2026-11-13: test scripts run headless with `--script`, and the process exit code reports pass or fail. | Derek |
| D-032 | 2026-11-13 | **Modular fictional interiors** appropriate to documented exterior building types. Historical provenance is preserved for exteriors; interiors are marked fictional. From P-013 rev. 1. | Derek |
| D-033 | 2026-11-13 | **Player-driven divergence of anchored historical content is allowed.** The historical record remains immutable while game state can diverge. Divergences are recorded with dates, causes and source references. Resolves Q-005. | Derek |
| D-034 | 2026-11-13 | **The full game calendar begins 1 January 1950. The first playable scenario begins in spring 1950,** using scenario data to establish the initial household and world state. Resolves Q-014. | Derek |
| D-035 | 2026-11-13 | **Fictional Fixture Street is approved as a temporary fallback for the first playable milestone** if historical research is incomplete. The fixture must be explicitly identified as fictional and must never be represented as actual Linden geography. Resolves Q-015. | Derek |
| D-036 | 2026-11-13 | **Engine version pinned: Godot 4.7.2 stable** (standard build), the latest stable release listed on godotengine.org when code began, as D-015 requires. Changing it needs a new entry here. | Pinned by Claude under D-015 |

### From the M0 review and M1 planning

| ID | Date | Decision | Source |
|---|---|---|---|
| D-037 | 2026-11-13 | **The first playable area is on Maynard Street,** at its Oliver Street end, about eight to ten houses on both sides. Resolves Q-001. Nothing is entered as historical data until the map readings are confirmed (finding F-058); until then the game runs on Fixture Street (D-035). | Derek |
| D-038 | 2026-11-13 | **M1 is delivered in two parts** with a review between them: M1-A, a small playable loop, and M1-B, the complete first week. The M1 milestone and its outcome (D-021) are unchanged. Scope and order are in [M1_PLAN.md](docs/M1_PLAN.md). | Derek |
| D-039 | 2026-11-13 | **Area and scenario are separate data, loaded through one world loader.** An area is streets, lots and building exteriors, in the same record shapes whether placeholder or researched. A scenario is always fictional: start date, which area, starting households and residents, seed. The simulation core never knows which area it is running. | Derek |
| D-040 | 2026-11-13 | **Saves are exact and built before the systems that use them.** A save holds the clock, random-stream states, households, residents (including the action in progress), relationships, event history, pending orders, and fingerprints of the data it was made from. "Reproducible" is defined by tests: save at an arbitrary moment, load and continue must give the same state hash as running straight through. | Derek |

### From the M1-A review

| ID | Date | Decision | Source |
|---|---|---|---|
| D-041 | 2026-11-13 | **The M1-A loop is good and worth extending.** Derek played the build and accepted the loop. Requested and added before M1-B: what each resident is doing shown as pop-up bubbles; clearer indication when something happens; background music. | Derek |
| D-042 | 2026-11-13 | **Simulation records stay plain dictionaries, defined in one file, under a strict rule that simulation state holds no fractional numbers.** From P-014. | Derek |
| D-043 | 2026-11-13 | *(Superseded for the main character by D-094.)* **For now, conversations play out.** A player's order does not interrupt a conversation already under way; the resident finishes talking and then obeys. Resolves Q-018; may be revisited. | Derek |
| D-044 | 2026-11-13 | **The activity bubbles, event signals and placeholder music added to M1-A are accepted.** The music remains a placeholder (Q-019). | Derek |
| D-045 | 2026-11-13 | **M1-B scope and order.** After authorization, implement only these eleven steps, in order, entirely on the fictional fixture: (1) four to six households, fifteen to twenty-five residents; (2) seven-day schedules with weekday, Saturday and Sunday behavior; (3) new action and place capabilities for interiors, institution entry, shopping and need fulfillment, defined and tested; (4) a fictional player-home interior, labelled fictional; (5) one fictional enterable institution; (6) the `fun` need and place-specific need actions; (7) behavior-based finances: attendance-based wages, rent, groceries, shortfall; (8) end-of-week summary from the event log; (9) building information view separating documented exterior facts from fictional interiors and fixture content; (10) menu save and load, with exact-save tests extended to every new state field; (11) a full-week playtest with pacing observations and the final M1 judgment. Maynard Street stays unconfirmed research and is not entered as data. No M2 systems or speculative abstractions. | Derek |
| D-046 | 2026-11-13 | **M1-B is authorized,** to the eleven steps of D-045. Derek also confirmed that D-042 stands. | Derek |
| D-047 | 2026-11-13 | **`SaveGame.restore(text, world)` is the single way to load a save,** returning `ok`, `error`, `simulation` and `changed_data` and never crashing on bad input; `Simulation.from_save()` is its low-level step; file writing reports failures as text; the core does not decide where saves are kept; tests never write to the per-user data folder. From P-015. | Derek |

### From the M1 judgment

| ID | Date | Decision | Source |
|---|---|---|---|
| D-048 | 2026-11-15 | **M1 is accepted.** Derek: "The M1 playability is good for now." This is the judgment M1 "done when" item 7 asks for; the milestone is done. Recorded in [M1_PLAYTEST.md](docs/M1_PLAYTEST.md) §4. | Derek |
| D-049 | 2026-11-15 | **Timetables by kind of day** (weekday, Saturday, Sunday). From P-016. | Derek |
| D-050 | 2026-11-15 | **Institutions are area data; interiors are fiction assigned by the scenario; actions name a kind of room.** From P-017. | Derek |
| D-051 | 2026-11-15 | **A conversation holds up what it interrupts,** and the interrupted activity's end moves back by the length of the talk. From P-018. | Derek |
| D-052 | 2026-11-15 | **Household money follows behavior:** wages per day worked paid Friday, rent Monday with shortfall carried forward, a pantry restocked at the store, money never below zero; every amount invented and never presented as historical. From P-019. | Derek |
| D-053 | 2026-11-15 | **Detail levels agree exactly only on what the calendar drives;** money agrees roughly. From P-020. | Derek |
| D-054 | 2026-11-15 | **Reports are read-only code in `game/sim/reports/`.** From P-021. | Derek |
| D-055 | 2026-11-15 | **One saved game in the per-user data folder, for now.** From P-022. Q-016 stays open for exported builds. | Derek |
| D-056 | 2026-11-15 | **Pacing answers from the M1 judgment:** relationships grow at an acceptable pace (pacing question 1), and the first week's lack of rent stays as it is (question 6). Neither is to be changed without Derek. The other pacing questions in `docs/M1_PLAYTEST.md` §3 remain open as observations. | Derek |
| D-057 | 2026-11-15 | **Polish pass (M1-P) authorized before M2:** keep iterating on playability, graphics, look and feel so the week feels like a well-polished, fun game. Still on Fixture Street; no M2 systems (fast-forward detail levels, life events, goals). Working scope and art approach are proposal P-023. | Derek |
| D-058 | 2026-11-15 | **The M1-P working look and scope are accepted.** Derek: "I am happy with the new look and feel. Continue on with those types of stylistic changes." From P-023: presentation first; the look drawn in code, with no bundled images or fonts; invented decorations chosen from IDs and never stored in simulation state; no M2 systems. Final art direction (Q-008) stays open. | Derek |
| D-059 | 2026-11-15 | **"Things to try this week" is authorized within M1-P:** a short list of suggestions for the player's household each week, worked out read-only from the event log and current state, like the other reports (D-054). It gives prompts and ticks them off; it adds no state, rewards or resident goals (those remain M2). | Derek |

### From the 2026-12-17 review

| ID | Date | Decision | Source |
|---|---|---|---|
| D-060 | 2026-12-17 | **Relationships steer everyday choices** (M1-C a). "Mutual regard" is the lower of two people's regard for each other. (1) The regard words the interface already uses (Friend at 20 or more, Friendly at 8, Unfriendly at -10 or less) move into `data/tuning/daily_life.json` so the simulation and the view share them. (2) Calling at a neighbor's: the household is chosen with weight 10 plus the caller's best mutual regard with any of its members (counted 0 to 60), so friends are called on far more often while strangers are still sometimes visited and new acquaintances keep forming. (3) Talking in the street: the per-minute chance that two people in reach start talking rises by 1 point per 10 mutual regard (at most +6) and is halved when mutual regard is below zero; the existing rule that people below -30 avoid each other stays. (4) Sitting out together: when spare time leads someone to sit out front, there is a 30% chance they go and sit out at a Friend's home instead, if that Friend is outdoors at home. All numbers are invented and `gameplay_tuned`; choices still draw from the seeded behavior stream, so the reference hashes change once. From P-024. | Derek |
| D-061 | 2026-12-17 | **Children of friendly households play together** (M1-C b). When a child goes out to play and another child from a household the first child's household counts as Friendly or better (any adult pair at Friendly or above), or a child they already count as a Friend, is playing outdoors, there is a 60% chance they go and play at that child's front instead. Playing side by side counts as company for both and changes their regard as a conversation does. Invented and `gameplay_tuned`. From P-025. | Derek |
| D-062 | 2026-12-17 | **"Bring meals to a neighbor"** (M1-C c). A new order for an adult of the player's household: carry 6 meals from your pantry to another household. Offered only when that household's pantry holds less than one day's meals or it has had a thin meal this week, and your own pantry would keep at least one day's meals. The helper walks to their door; the meals move when they arrive (lost if the order is dropped on the way). Each member of the helped household gains +8 regard toward the helper and +4 toward the rest of the player's household; a `helped_neighbor` event is logged. Cost: the meals (which cost money to replace) and the helper's time. The meal count and regard gains are invented, `gameplay_tuned`. From P-026. | Derek |
| D-063 | 2026-12-17 | **"Invite a neighbor over"** (M1-C d). A new order naming a neighbor already met and not below the avoidance line. The visit is set for 19:00 today if ordered before 17:00, otherwise 19:00 tomorrow; at most one invitation is pending at a time, and it is part of the saved state. At the hour the guest walks over (unless away at work or school, asleep by timetable, or now below the avoidance line, in which case they send regrets, logged), comes into the player's home and stays 60 minutes. The guest is given one meal from the player's pantry. Everyone of the household at home gains company and fun as in a conversation, and regard between the guest and each host present rises as after a long talk. The home cutaway shows the guest. Invented and `gameplay_tuned`. From P-027. | Derek |
| D-064 | 2026-12-17 | **A game's first day gets its birthdays** (M1-C e). Starting a new game runs the birthday part of day-level work for the starting day, so a birthday on that day is not skipped. Wages and rent are not run for the starting day, so week one stays rent-free as D-056 keeps it. The fixture has no birthday on its start day, so today's game is unchanged; the fix matters for later scenarios. From P-028. | Derek |
| D-065 | 2026-12-17 | **Commit Godot's `.uid` and `.import` files; keep `game/.godot/` ignored.** Reasoning in `docs/ARCHITECTURE.md` §5. No effect on behavior or hashes. To be checked against the Godot 4.7 documentation before it is confirmed. From P-029. | Derek |
| D-066 | 2026-12-17 | **Maynard Street readings confirmed in general.** Derek viewed the crops of the full-resolution 1951 and 1957 sheet 62 and confirmed the readings (F-059 to F-065) without checking row by row: high-confidence readings are `verified`, medium-confidence elements stay `probable`, low-confidence items unknown. On his instruction to make a best effort: the "A1" and "J." labels are recorded as printed with their meaning unknown; porches from dashed outlines are a `hypothesis`; the area is rows N1–N10 and S1–S10. Detail in `docs/research/MAYNARD_CONFIRMATION.md`. Entering the area as data is a separate step that Derek authorizes. | Derek |
| D-067 | 2026-12-17 | **Library of Congress Sanborn images may be reproduced in the project with the Library's credit line**, on the Library's statement that its online Sanborn Maps Collection "is in the public domain and is free to use and reuse". Resolves Q-011 for this source only; other maps and photographs are still decided per source. | Derek (best-effort judgment accepted) |
| D-068 | 2026-12-17 | **M1-C is accepted.** Derek played the build: "I think it looks good. I gave it a good test." Recorded in `docs/M1_PLAYTEST.md`. Proposals P-030 to P-033 (how the wording of D-060 to D-063 was read, and the goals) remain open until he confirms them. | Derek |
| D-069 | 2026-12-17 | **Milestone M1-D "Maynard Street" is authorized:** enter the confirmed Maynard Street readings (D-066; rows N1–N10 and S1–S10, the street, and as much of Oliver Street at the corner as the area needs) as historical area data under `data/historical/` with provenance, and switch the game from Fixture Street to a fictional scenario on Maynard Street. Fixture Street stays for tests and development. Residents, households, interiors, jobs and amounts remain invented and labelled. Choices with lasting consequences made on the way are recorded as proposals. | Derek |

### From the playability redesign

| ID | Date | Decision | Source |
|---|---|---|---|
| D-070 | 2026-12-22 | **Milestone M1-E, a playability redesign, is authorized.** Derek, after playing Maynard Street: "It's confusing as it is right now." What confused him: not knowing what to do, too much on screen, and not knowing who he is. The specification is [MAIN_CHARACTER.md](docs/MAIN_CHARACTER.md). | Derek |
| D-071 | 2026-12-22 | **The player plays one main character.** The player decides what that person does and it happens at once; left alone, they carry on with sensible habits; going to work is a choice each morning. The rest of the family live on their own and can be talked to or asked to do something. Supersedes the part of D-014 by which the player directs individual members of the household; one household and autonomous neighbors stand. | Derek |
| D-072 | 2026-12-22 | **The story and the player's family start at 62 Maynard St.,** not No. 60. Supersedes that part of P-042. | Derek |
| D-073 | 2026-12-22 | **The player creates the main character and family:** name, age, man or woman, hair, clothes, two personality traits and a job for the main character; then up to five family members with names, ages and looks. | Derek |

### From the M1-E review

Derek played M1-E: "This is excellent progress. The playability is much better. All fine." The last two words answer the question whether P-030 to P-053 are fine as they are. P-0xx in the text below is the number a decision had as a proposal; each D-number is that number plus 45.

| ID | Date | Decision | Source |
|---|---|---|---|
| D-074 | 2026-12-22 | **M1-E is accepted.** The street, building pages and scenario of M1-D are accepted as part of it: he gave no separate judgment of M1-D, but confirmed all its proposals. The measured lots and outlines have still not been checked by a person (F-066 to F-070), and their provenance statuses do not change. | Derek |
| D-075 | 2026-12-22 | **How D-060 and D-061 are read where the wording leaves room** (M1-C steps 3 and 4). (1) "A Friend outdoors at home" (D-060 part 4) is a Friend from another household who is sitting out in front of their own home; if there are several, the warmest. The newcomer sits 42 inches beside them. (2) "Adult" (D-061, and the helper in D-062) is a resident aged 18 or more, a new tuning value `adult_min_age` (`gameplay_tuned`). A household "counts as Friendly" with another when the best mutual regard between an adult of each is at the Friendly level. (3) Two children playing side by side become a `play_together` action for both, ended at the newcomer's playtime or earlier if the timetable or an order calls one away; it is settled through the conversation code and logged as a `conversation` event with a new field `play: true`, so the week summary, regard displays, first meetings and history treat it as a meeting. A child may only be joined while playing alone at their own front. From P-030. | Derek |
| D-076 | 2026-12-22 | **How D-062 ("Bring meals to a neighbor") is read where the wording leaves room** (M1-C step 5). "This week" for a thin meal means since Monday. The conditions are checked when the order is given and again when the helper sets off; if they no longer hold, the order fails (`order_failed`, reason `meals`) and nothing leaves the pantry. The meals leave the pantry as the helper sets off and arrive at the door; the helper then waits at the door 15 minutes (`visit_wait_minutes`) like a caller. Regard gains toward household members the helped family has never met create a relationship record for them (so they then count as "met" in the interface). Refusals are worded for the player and also used to grey the order in the interface (`Simulation.order_refusal`). From P-031. | Derek |
| D-077 | 2026-12-22 | **How D-063 ("Invite a neighbor over") is read where the wording leaves room** (M1-C step 6). "Already met" and "not below the avoidance line" are judged between the member who issues the invitation and the guest (mutual regard of -30 is allowed, -31 is not). "Away" includes being off the street for any reason at the hour. A guest already in a conversation at the hour finishes it and then comes (D-043); a child guest playing with another child stops and is settled. The meal fills the guest's hunger as a full meal would; with an empty pantry there is no meal and the visit goes ahead. "Everyone of the household at home" means members inside the home and not asleep, minute by minute; the regard settlement at the end is with those present at the end, as one 60-minute `conversation` each (so it counts as talk in the week summary and goals), with the usual conversation rule, which can occasionally lower regard. The guest does not answer the host's door. The interface labels anyone of another household inside the player's home "(guest)". From P-032. | Derek |
| D-078 | 2026-12-22 | **Weekly goals after M1-C** (step 7, within D-059). Two goals use the new orders ("Help a neighbor in need", "Have a neighbor over": the visit counts only if someone of the household was at home). Thresholds are raised so a household left alone does about half of a week's suggestions: meet everyone on the street not yet met (all but children under the play age), four days running of new faces, and three goals asked of every member old enough to talk: four hours with neighbors, neighbors on five different days, people from three households; "Make friends" asks for three Friend pairs. Children's play together and the hour of a visit count as talk. Thresholds stay constants in `week_goals.gd`, as gameplay prompts. Measured: the default seed's first week now does 4 of the 7 shown. (Since M1-E the goals are no longer on the main screen, D-098.) From P-033. | Derek |
| D-079 | 2026-12-22 | **Coordinate reference for the Maynard St. area** (M1-D part 1). Feet, in a flat local frame tied to the street corner as drawn on 1951 sheet 62 (not georeferenced): origin where the centre lines of Maynard St. and Oliver St. cross; x along the Maynard centre line away from Oliver St. (toward Salem St.); y 90 degrees anticlockwise from x (across Maynard toward block 25, so block 24 has y below 0 and the store lot across Oliver St. has x below 0). Pixels become feet with two scales, because the sheet is not drawn at one: 3.110 px per ft along the sheet's horizontal from its printed scale bar, and 2.905 px per ft along its vertical from Maynard St.'s printed 40 ft width (F-066). The conversion and every reading are in `research/sanborn/maynard_measure.py`. From P-034. | Derek |
| D-080 | 2026-12-22 | **How mapped buildings are represented** (M1-D part 1). A building's `footprint` is the largest rectangle, aligned with the area's axes, inside the solid outline of its main block; rear parts, wings, bays and the narrower leg of an L are described in a text list `mapped_details`, not as geometry, because the model has one footprint per building and the view draws footprints as rectangles. Garages and other outbuildings are separate buildings (`building_type` "garage") on their lots. Porches (dashed outlines) are a list of sides in `porches`, with field-level provenance `hypothesis` (D-066) and no geometry. Stories are stored whole in `stories` with `half_story` for "1½" and `stories_as_printed` as printed. `building_type` is what the map says: "dwelling" for "D" (the map does not say how many households, F-063), "store", "garage"; `construction` and `roof` are as printed, read against the 1951 key (`null` where not read). From P-035. | Derek |
| D-081 | 2026-12-22 | **The Maynard St. area's extent and exits** (M1-D part 1). The area holds rows N1–N10 and S1–S10 (D-066), the vacant lot between N9 and N10, Oliver St. from the Bellvale St. street line to the rear lot line of block 25, and the lot of the store at 178 Oliver St. across Oliver St. (needed later as the area's one enterable building). Its `boundary` is a design choice, not a historical claim. Exits are historical-layer records at the points where the boundary crosses a street's centre line (Maynard toward Salem St., Oliver toward Bellvale St., Oliver toward Claremont Av.); each claims only that the street continues there. From P-036. | Derek |
| D-082 | 2026-12-22 | **Record shapes for researched areas** (M1-D part 1). One file per entity type in the area's directory (`area.json` with the `area_name` header, `streets.json`, `lots.json`, `buildings.json`). An `area` record carries `boundary` and `coordinate_reference`. `field_provenance` holds one provenance block per field that is less certain than the record (WORLD_DATA_MODEL §2). For `between_sources` dates, the date is that of the earlier source and `from_bounds` / `to_bounds` name both sources, so no year is invented; a lot redrawn between sources is a new record with `replaces`. Lots carry `sanborn_block`, `street_id`, `street_address_numbers`, and where printed `old_numbers` and `label_as_printed` (with `label_meaning` "unknown"). The validator requires every historical record and every field block to cite a finding logged in `FINDINGS.md`; the loader no longer rounds area files and can load an area alone (`WorldLoader.load_area`). From P-037. | Derek |
| D-083 | 2026-12-22 | **Which historical records a scenario uses: those valid on its start date** (M1-D part 2, answers Q-021). The world loader keeps a record of the area only if its `valid` interval covers the scenario's `start_date`: from `from` (inclusive) to `to` (exclusive), `null` meaning not ended; a record without `valid` is always kept. A start dated `between_sources` counts as not yet begun and an end dated `between_sources` as not yet ended, on any date, because the date of the change is not known: so a spring 1950 game has the two vacant lots and the "A1" garage and not No. 63 or its 1957 lot, and so would a later start until the data dates those changes more closely (to be settled when play crosses the decade, M2/M3). Records whose presence on the start date is a `hypothesis` (every record shown in March 1951) are used, and the building page says that their presence is a hypothesis. `WorldLoader.load_area(path)` without a date still loads every record, for checking data. The rule lives in `sim/io/world_loader.gd` (`valid_on`) and names no place; the validator now checks that `valid` dates and precisions are readable. From P-038. | Derek |
| D-084 | 2026-12-22 | **A scenario may add fictional institutions to its area** (M1-D part 2). A scenario file may hold `institution` records (fiction layer, `"status": "fictional"`), same shape as an area's (`building_id`, `name`, `kind`, `hours`); the loader adds them to the area after the area's own records, refuses one in an unknown building or in a building where the area already has an institution, and checks the hours (whole minutes, open before close, a value or `null` for each kind of day). This is how the store at 178 Oliver St. becomes enterable: its building record stays as researched (D-023), its name stays a description ("Store, 178 Oliver St."), and its kind and hours are invented. It adds to D-050 (institutions are area data) for the case the record does not document; a documented institution would still be area data with sourced provenance. From P-039. | Derek |
| D-085 | 2026-12-22 | **Fictional floor plans for the mapped building types** (M1-D part 2, under D-032). Plans are made for the types the map gives (`dwelling`, `store`), sized to the measured footprints, and say which side their front rooms are on (`front_side`, in the area's frame), so a plan can face the street; the loader refuses an assignment whose rooms do not all lie inside the building's footprint. Four plans added: a two-story house's main rooms (24 × 28 ft, for the player's home), a small house that fits every 1950 dwelling (20 × 22 ft, in two orientations) and a corner store's ground floor (32 × 21 ft). One floor is shown, a two-story house's main rooms drawn as one; a 1½-story house uses the small plan. All invented. From P-040. | Derek |
| D-086 | 2026-12-22 | **Fictional residents' names come from an authored pool** (resolves Q-017). `data/fiction/names.json` holds widespread period first names and plainly invented family names written for this game, with no ethnic, religious or national assumptions built in; nothing is taken from a census, directory or newspaper (CLAUDE.md rule 7). From P-041. | Derek |
| D-087 | 2026-12-22 | **The Maynard Street scenario** (`maynard_street_spring_1950`, M1-D part 2). Starts Monday 3 April 1950 at 06:00, seed 1950, using the records valid that day (P-038). 18 fictional households and 53 fictional residents occupy the 1950 dwellings, two-number buildings as two households; the player's household (the Dellows) lives in the 2-story house at No. 60. Jobs are mostly off the map; wages, rents, money and pantry are invented on the fixture's scale. The store at 178 Oliver is the street's enterable shop with invented hours (P-039). (No. 60 superseded by D-072; the 06:00 start by the 07:00 start of M1-E.) From P-042. | Derek |
| D-088 | 2026-12-22 | **The interface's words about the place come from the area data** (M1-D part 2, step 4; CLAUDE.md rules 6 and 9, D-035). The Maynard St. area record gains four descriptive fields for the interface: `short_name` ("Maynard St., Malden"), `mapped_from` ("the 1951 Sanborn map"), `mapped_from_full` (sheet 62, volume corrected to March 1951, with the 1957 changes) and `credit_line` (the Library of Congress credit line, D-067). `view/describe.gd`'s `place()` builds every on-screen statement of what the place is from those fields and the area's `fictional` flag: the always-visible badge (in every view, including the postcard view), the title's subtitle and note, the welcome card, the help sheet, the weekly paper's masthead line ("the game's own paper; everyone in it is invented", with no claim that such a paper existed) and the building page's stamp. A stand-in area keeps its red "FICTIONAL TEST STREET: not a real place" wording; a researched area gets a teal badge "Maynard St., Malden · as on the 1951 Sanborn map / Street and buildings from the map; residents and interiors invented", with the full sentence as its tooltip. Place names on screen come from data (the home's street, written out: "Maynard St." becomes "Maynard Street"). From P-043. | Derek |
| D-089 | 2026-12-22 | **Maynard Street is the default game** (M1-D part 2, step 4, D-069). New game starts `maynard_street_spring_1950`. Fixture Street stays for development with `-- --scenario fixture_street_spring_1950` on the game itself, which the self-check and screenshot modes also honour (both default to Maynard). Continue and Load game load a save with the scenario recorded in it (`scenario_id`), whatever New game would start; the self-check proves this by loading its save with New game pointed at no scenario. `--show building` in screenshots shows the player's home. From P-044. | Derek |
| D-090 | 2026-12-22 | **What the building page shows for a documented building** (M1-D part 2, step 4, D-019, D-023, D-032). A larger page: the record's readings (address as printed, use, stories as printed including "1½", construction, roof, porches, the measured main block), each with a coloured status dot taken from the field's own provenance block or else the record's; "how it is known", one entry per field-level block with its reasoning (presence in April 1950 and porches are hypotheses); when the record holds, in words from its `valid` block ("gone after March 1951, by 1957"); parts of the outline not drawn; the sources (each source and locator once, with its finding) and the credit line. Long notes are shortened on the page and given whole in the panel's tooltip and in the text version. Interior and residents keep their FICTIONAL panels. `BuildingInfo.describe()` (read-only, D-054) carries these fields; nothing in simulation state or the hashes changes. The page's sketch follows the record where it can: a 1½-story house has a 3 ft knee wall under a steeper roof with windows in the gable, a garage is one 8 ft story with a flat roof and a wide door in the colour of its mapped construction, a store mapped as frame is clapboard rather than brick, and a porch is drawn where the record maps one. Those heights and colours are presentation, not historical claims. From P-045. | Derek |
| D-091 | 2026-12-22 | **Walks turn at the corner between two streets** (M1-D part 2, step 5; a simulation change). On the Maynard St. area a walk between a point nearest Maynard St. and one nearest Oliver St. (the store, the Oliver St. exits) went in a straight line across lots and through houses. `Area.route` now adds one waypoint where the two streets' centre lines cross, moved out to the curbs on the walker's side of each street, and `Behavior` passes an outdoor walker's position so their walks turn too. Derived from the street geometry, like doors and fronts; not a historical claim about how anyone walked. An area with one street never gets a corner: the fixture's paths and every fixture reference hash are unchanged. The Maynard hashes recorded at step 6 include it (the unattended week's hash before it was `cd4b598f…`). From P-046. | Derek |
| D-092 | 2026-12-22 | **How the view draws a researched area** (M1-D part 2, step 5; presentation only, D-058). Streets run on into the haze only past an end with an exit; where two streets meet, sidewalks are drawn under both roadways and each curb, gutter and wheel track is cut where it crosses the other roadway. Fences never stand on a street or sidewalk (a corner lot's side street). Garages are one 8 ft story under a flat roof with a lip, in a colour from their mapped construction (concrete block light grey, metal-clad or iron grey, frame painted), with a wide door on the wall toward the street; no windows, chimney, garden or walk. An invented driveway runs from a garage's door to the curb where that strip clears every other building. A 1½-story house has a 3 ft knee wall above its story, a steeper roof (rise 0.6 of the short side) and a dormer. Porches are drawn on the door wall of houses whose record maps one (a hypothesis, D-066). A store mapped as frame is painted clapboard. Lamps, poles, hydrants, drains and parked cars keep off other streets, corners and driveways. On a crowded street (zoomed out), a neighbor's older bubble that would have to stack away from its figure, or cover the home's pill, is left out (hover still shows it), and a building's count pill that would cover another is left out. Lit windows flicker in one step a second per house, staggered, and which still things are on screen is worked out per view, not per frame, to keep the draw time of 53 residents under the 4 ms target. From P-047. | Derek |
| D-093 | 2026-12-22 | **The family record** the creation screen hands to the simulation, and `game/sim/family.gd` which checks and applies it. Detail: [MAIN_CHARACTER.md](docs/MAIN_CHARACTER.md) §3. From P-048. | Derek |
| D-094 | 2026-12-22 | **How the main character takes orders and behaves when left alone.** Orders act at once and end a conversation (supersedes D-043 for the main character only). Detail: [MAIN_CHARACTER.md](docs/MAIN_CHARACTER.md) §4. From P-049. | Derek |
| D-095 | 2026-12-22 | **Conversations have an approach** (friendly chat, ask about them, share a joke) whose success depends on the other person's traits. Detail: [MAIN_CHARACTER.md](docs/MAIN_CHARACTER.md) §4. From P-050. | Derek |
| D-096 | 2026-12-22 | **Very hungry people end a conversation** and do not start another. Detail: [MAIN_CHARACTER.md](docs/MAIN_CHARACTER.md) §4. From P-051. | Derek |
| D-097 | 2026-12-22 | **A settling-in story** for the first week, one next step at a time, read-only from the event log. Detail: [MAIN_CHARACTER.md](docs/MAIN_CHARACTER.md) §5. From P-052. | Derek |
| D-098 | 2026-12-22 | **A simplified main screen** that follows the main character; lists and numbers move behind buttons. Detail: [MAIN_CHARACTER.md](docs/MAIN_CHARACTER.md) §6. From P-053. | Derek |

### From the request for a year of life

Derek: "Yes - lets do the time skips, life events and more "real life" happenings. Adding some history into it would be great too - real life events from the Malden and Boston area at that time." D-100 to D-103 are his answers to four questions.

| ID | Date | Decision | Source |
|---|---|---|---|
| D-099 | 2026-12-22 | **The first stage of M2, "A Year on the Block", is authorized:** time skips, life events, everyday happenings, and real 1950 events from the Malden and Boston area (which brings part of M3's timeline forward). Detail: [YEAR.md](docs/YEAR.md). | Derek |
| D-100 | 2026-12-22 | **The game asks first** about big moments in the player's own family; neighbors' lives unfold by themselves. | Derek |
| D-101 | 2026-12-22 | **Sad events are gentle:** lost jobs, illness that passes, neighbors moving away. Nobody dies during 1950. | Derek |
| D-102 | 2026-12-22 | **History shows as news of the day, as talk between neighbors, and in daily life.** No scrapbook. | Derek |
| D-103 | 2026-12-22 | **Time can be skipped to tomorrow, by a week, or to the next event,** always stopping for important family moments. | Derek |

### From the answers after M2's first stage

Derek answered three questions with "1. Yes. 2. Yes. 3. All fine.": bills, same-sex couples, and P-054 to P-060 as they are. Two more answers settled how such couples appear. D-104 to D-110 are P-054 to P-060 (add 50).

| ID | Date | Decision | Source |
|---|---|---|---|
| D-104 | 2026-12-23 | **A skip simulates every minute.** The main character meanwhile lives as other residents do, and a skip ends in the morning. [YEAR.md](docs/YEAR.md) §2. From P-054. | Derek |
| D-105 | 2026-12-23 | **Life events and their rates** as in [YEAR.md](docs/YEAR.md) §3, all `gameplay_tuned`; a quiet first week; an unanswered choice settles at midnight with the answer that changes least; everyone keeps their own surname. (That courting couples are a man and a woman is superseded by D-112.) From P-055. | Derek |
| D-106 | 2026-12-23 | **People who move away stay on record,** marked as gone; homes stand empty a while; six invented households may move in. From P-056. | Derek |
| D-107 | 2026-12-23 | **Everyday happenings are data** (`data/fiction/life/happenings.json`): a text, two or three answers, and small effects. From P-057. | Derek |
| D-108 | 2026-12-23 | **Holidays:** work away from the street and school are off and the day is paid; the store stays open. School holidays are invented dates. From P-058. | Derek |
| D-109 | 2026-12-23 | **Talk of the news:** two people may bring up a recent real event, never before it happened. From P-059. | Derek |
| D-110 | 2026-12-23 | **A `timeline_event` record** holds the date and how well it is known, the day it is shown, a wording of the game's own, and `effects` that must be marked a hypothesis. [WORLD_DATA_MODEL.md](docs/WORLD_DATA_MODEL.md) §13. From P-060. | Derek |
| D-111 | 2026-12-23 | **Households have bills besides rent and food:** heating, and clothes. Amounts and rules are proposal P-061. Resolves Q-023. | Derek |
| D-112 | 2026-12-23 | **Same-sex couples appear, and are treated the same as everyone:** courting, engagement, wedding, home and children work alike, among the neighbors by themselves and in the player's own family by choice. This is a deliberate departure from history in favor of play (D-004). It says nothing about how such couples lived in 1950, which has not been researched. Resolves Q-022. | Derek |

### From the request for arrow keys

| ID | Date | Decision | Source |
|---|---|---|---|
| D-113 | 2026-12-23 | **The arrow keys move the main character** up, down, left and right. Dragging with the mouse still moves the map. | Derek |

### From the second playability review

| ID | Date | Decision | Source |
|---|---|---|---|
| D-114 | 2026-12-28 | **Friendship is made by the player.** While time is passed over acquaintances hold steady; real friends come only from what the player does, and friends then do things: drop in, lend a hand, ask favors, share news. With it: neighbors say hello and the player chooses whether to stop; one key does what is in front of you; the guide card catches up after a skip; the page about skipped time tells moments instead of counts. | Derek |
| D-115 | 2026-12-28 | **D-114 as built is accepted ("I love it"), and the review's other suggestions are authorized:** neighbors with interests, a worry and a hope; a livelier family; things to save for; seasons on the street and small gatherings, labeled as invented. And: the defects in full screen on a 16-inch laptop are to be resolved. | Derek |

### Toward the M2 release

D-117 to D-125 are P-061 to P-069, confirmed as written ("I enjoy the proposals as you have written P-061 to P-069. They can be implemented."). Where other documents say P-061 to P-069, read these. The snow in D-124 (four-day spells of lying snow) is replaced by P-070.

| ID | Date | Decision | Source |
|---|---|---|---|
| D-116 | 2026-12-29 | **D-115 as built is accepted. The game gets weather patterns:** rain, and snow that falls and accumulates. Flickering fence posts on the title screen are to be fixed. And: summarize where the project is, bring the working documents up to date, and **work towards a milestone release**. | Derek |
| D-117 | 2026-12-29 | **How bills work** (D-111). Mondays bring heating: $9 from November to March, $5 in spring and fall, $2 in summer. The first Monday of a month brings clothes and things for the house: $8 a person, plus 30% of what the household has beyond $60. Clothes wait when they would leave less than a week's rent and food; unpaid heating is not carried forward, but the home is chilly and everyone in it enjoys the week less. Three households without wages get a little more invented income. All invented, `gameplay_tuned`. *(was P-061)* | Derek |
| D-118 | 2026-12-29 | **How same-sex couples come about** (D-112). A quarter of the courtships that begin are between two women or two men (`same_sex_percent`, not a statistic). Two single adults join the street, Evelyn Hollinby and Martin Lorrow (55 residents instead of 53, D-087), because only two neighbors were free to court. Two of the now eight invented households who may move in are such couples. A same-sex couple who want a baby adopt one, after the same wait. *(was P-062)* | Derek |
| D-119 | 2026-12-29 | **How steering by hand works** (D-113): directions are those of the screen; steps act at once through `steer` orders and time passes as on any walk; pushing at a door goes in; indoors an arrow goes to the next room or out; W, A, S, D keep moving the view. [MAIN_CHARACTER.md](docs/MAIN_CHARACTER.md) §6 "As built". *(was P-063)* | Derek |
| D-120 | 2026-12-29 | **How D-114 works.** Neighbors no longer begin talks with the main character (P-049, P-050 otherwise unchanged): they greet, at most once in three hours each, or knock. While time is passed over the main character still talks with people, but that brings nobody's regard past 5 (Friendly is 8, Friend 20) and never lowers it. Every few days a grown-up friend who finds you at home comes to the door: with meals if the family is ill or short of food, else to say hello or ask one of six invented favors; you can ask them in for an hour. Three happenings have an answer that needs a friend. A friend passes on one piece of recent news in a talk. The first week's chapter closes after day ten, or after a skip of three days or more. The key is E or Enter. [MAIN_CHARACTER.md](docs/MAIN_CHARACTER.md) §4 to §6. *(was P-064)* | Derek |
| D-121 | 2026-12-29 | **What neighbors care about** (D-115). Everyone from eight up has two interests, a hope and a worry from an invented pool (14, 10 and 10), settled by the game's seed. They come out one at a time in talks: interests to anyone, a hope once Friendly, a worry to a Friend. Known ones become ways to talk; asked after three times, days apart, a hope or worry always turns out well. [MAIN_CHARACTER.md](docs/MAIN_CHARACTER.md) §4. *(was P-065)* | Derek |
| D-122 | 2026-12-29 | **Evenings with the family** (D-115). Someone tells something over supper; the family can be gathered round the radio once an evening; every few days a child or partner asks for something small. All invented. *(was P-066)* | Derek |
| D-123 | 2026-12-29 | **Things to save up for** (D-115). Eight things from a flower bed ($12) to a television ($280), prices invented. One is chosen; a third of what is over each payday is put by for it, out of reach of the bills. Each makes home a little better and is seen in the house. *(was P-067)* | Derek |
| D-124 | 2026-12-29 | **Seasons and gatherings** (D-115). Leaves turn and fall; in winter snow comes and goes in four-day spells from the seed, which is the game's own weather and never presented as a record. Six invented gatherings a year next door to the player's home: spring clean-up, cookout, lemonade stand, leaf raking, digging out after the first snow, an evening of lights on 23 December. The last names no holiday. *(was P-068)* | Derek |
| D-125 | 2026-12-29 | **The whole screen is used** (D-115). The layout is at least 1280 by 720 and takes whatever more the window's shape gives (stretch aspect "expand" in place of "keep"). *(was P-069)* | Derek |
| D-126 | 2026-12-31 | **Going inside shows the inside.** "It would be nice to when you go inside of the store, you're presented with an inside view - same with all houses - similar to 'home' for the main character." How: P-072. | Derek |
| D-127 | 2026-12-31 | **Saved games work across versions.** "I'd also like the saved game file states to 'work' via new versions and not have any issues. Do not make save game states version dependent. The schema should be able to evolve as we develop." A save is never refused, warned about or treated differently for its version, or because data files have changed. This changes D-047 where it had other formats refused. How: P-073. | Derek |
| D-128 | 2026-12-31 | **More "chaos" and variety in what happens day to day**, as "a deep feature implementation to add depth and richness to the game". How: P-074. | Derek |

### The first release

Derek, after the last build: "I think this is great. All of that in Decisions.md is fine. Lets make this a 1.0 release and make an app I can double click. Then we will build more features as minor releases and UX/UI improvements." D-129 to D-133 are P-070 to P-074 (add 59), confirmed as written; where other documents say P-070 to P-074, read these.

| ID | Date | Decision | Source |
|---|---|---|---|
| D-129 | 2026-12-31 | **How the weather works** (D-116). Each day's weather is worked out from the game's seed and the date and never stored. Rain on about one day in four or five, short showers in summer; from December to mid-March cold spells (what falls is snow) and mild ones (rain, which melts it). Snow has a depth: it grows while snow falls, goes slowly in the cold and fast in the mild, and is gone by April. **Invented, and labeled so on screen; not a record of 1950's weather.** On a real event's day with weather of its own (the great storm, the dim sky) nothing invented falls. In rain and heavy snow neighbors do not sit out, call or play outdoors, and go in when it starts; they still shop and work. The dated gatherings stay dry. Seen as puddles, wet streets, umbrellas, white roofs and lawns, and banks along the curbs; heard as rain; told in words under the date. [YEAR.md](docs/YEAR.md) §3. *(was P-070)* | Derek |
| D-130 | 2026-12-31 | **What the M2 release is:** version 0.2, "A Year on the Block": what is built today, once it has passed the checklist in [RELEASE_M2.md](docs/RELEASE_M2.md). Three things the roadmap listed under M2 move to M3: a routine detail level, businesses whose fortunes change, and household switching (Q-007). **The version is 1.0, not 0.2 (D-134).** *(was P-071)* | Derek |
| D-131 | 2026-12-31 | **How going in works** (D-126). Every house on the street and the store open from inside when the main character goes in, in the same view as home. One is asked in by anyone at home and up who has met the main character and does not dislike them, from 8:00 to 21:00; strangers have to say hello first. Living room and kitchen are open to a visitor; bedrooms, the stockroom and the back room are not. Once a day in each house there is a cup of something at the kitchen table, which is good for both. When nobody is left up, or it gets late, a visitor sees themselves out. Each house has its own wallpaper, furniture, and a thing or two of its own; all of it is invented and the view says so. *(was P-072)* | Derek |
| D-132 | 2026-12-31 | **How saves stay loadable** (D-127). `sim/io/save_mender.gd` compares what a save holds with what a new game would have: what is missing gets the new game's value; what points at something that no longer exists is let go gently (someone whose house is gone gets another; money put by for a thing no longer sold is given back); what is not recognized is kept and written back. There is no version check anywhere and no conversion step per version. A save is refused only if it is not readable, has no people in it, or is of a street that is not in the game. The save before the last is kept beside it and used if the last is spoiled. Eleven real saves, from M1-B on, are kept in `game/tests/saves/` and every one must load and play on; one is added at each release. *(was P-073)* | Derek |
| D-133 | 2026-12-31 | **What goes on from day to day** (D-128), all of it invented: **37 incidents** (a kite up a tree, a quarrel over a hedge, a pram race, a mouse in the store), two to four planned a day by season and weather among whoever is about, marked with a "!" on the street; they run their course alone, or the player goes over and takes a hand; some lead to others days later. **Eight little stories** told in steps over some weeks, where each answer decides the next. **24 more everyday choices**, 7 favors and 6 requests, and choices now turn up at any hour. **53 pastimes**, so that people sweep, rake, skip rope, mend and bake instead of being "at home". Each new game has its own seed, so no two go the same way. *(was P-074)* | Derek |
| D-134 | 2026-12-31 | **This is version 1.0, released as an app to double-click.** M2 is accepted with it. From here on, new features and improvements to the interface come as minor releases (1.1, 1.2); repairs as patches (1.0.1). [CHANGELOG.md](CHANGELOG.md) says what each brought. Resolves Q-025. | Derek |

## Proposals

None is a confirmed decision until Derek confirms it.

| ID | Proposal | Why |
|---|---|---|
| P-075 | **How the app is built** (D-134; answers Q-016). `tools/build_app.sh` makes `build/The Neighborhood.app` and a zip of it, for Apple and Intel Macs, from a copy of the project with `data/` inside; an exported game reads `res://data`, the repository keeps `data/` beside the project as before. Saved games stay in the per-user folder, the same one the project uses, so games already saved open in the app. The version is `config/version` in `game/project.godot`; the title screen shows it. The app is signed "ad hoc", without an Apple developer account. Built apps are not in version control; the export presets are. The icon is drawn for the game (`game/icon.svg`). | One command, no account, and nothing about the repository changes. An Apple signature costs a yearly fee and is needed only to give the app to others without a warning. |

### Closed proposals

Kept so that older references resolve.

| ID | Original proposal (summary) | Outcome |
|---|---|---|
| P-001 | Godot 4, statically typed GDScript | Confirmed as D-015 |
| P-002 | 2D isometric; geometry stored in real-world feet | Confirmed as D-016 |
| P-003 | Separate, deterministic simulation core | Confirmed as D-017 |
| P-004 | Real calendar played as seasonal chapters: one live week per season, with fast "interlude" simulation between | **Not adopted.** Replaced by continuous time, D-013. |
| P-005 | Original: "Residents age one year per calendar year." Revised (rev. 1): age derived from date of birth, changing on each resident's own birthday; meaningful stage transitions; no elaborate biological simulation | Revised wording confirmed as D-030 |
| P-006 | Player adopts one household; others autonomous; switching deferred | Confirmed, with added detail, as D-014 |
| P-007 | Fixed, anchored and free history | Confirmed as D-018 |
| P-008 | Provenance on every historical record | Confirmed as D-019 |
| P-009 | JSON data in four separated layers | Confirmed as D-020 |
| P-010 | Original: "GUT (Godot Unit Test) as the one accepted add-on, run headless." Revised (rev. 1): no framework yet; start with what the engine provides; evaluate frameworks when code exists | Revised wording confirmed as D-031 |
| P-011 | First playable: "A Week on the Block" | Confirmed as D-021 |
| P-012 | Fictional dev fixture until research is ready | Confirmed as D-022 |
| P-015 | `SaveGame.restore()` as the single way to load a save; failures reported, not fatal; tests keep out of the per-user data folder | Confirmed as D-047 |
| P-014 | Simulation records as plain dictionaries with no fractional numbers in state, in place of typed state classes | Confirmed as D-042 |
| P-016 | Timetables by kind of day | Confirmed as D-049 |
| P-017 | Institutions are area data; interiors are fiction assigned by the scenario | Confirmed as D-050 |
| P-018 | A conversation holds up what it interrupts | Confirmed as D-051 |
| P-019 | Household money follows behavior | Confirmed as D-052 |
| P-020 | Detail levels agree exactly only on what the calendar drives | Confirmed as D-053 |
| P-021 | Reports are read-only code in `game/sim/reports/` | Confirmed as D-054 |
| P-022 | One saved game, in the per-user data folder, for now | Confirmed as D-055 |
| P-023 | Scope and working look of the M1-P polish pass | Confirmed as D-058 |
| P-024 | Relationships steer everyday choices | Confirmed as D-060 |
| P-025 | Children of friendly households play together | Confirmed as D-061 |
| P-026 | Bring meals to a neighbor | Confirmed as D-062 |
| P-027 | Invite a neighbor over | Confirmed as D-063 |
| P-028 | A game's first day gets its birthdays | Confirmed as D-064 |
| P-029 | Commit Godot's .uid and .import files | Confirmed as D-065 |
| P-030 | How D-060 and D-061 are read where the wording leaves room | Confirmed as D-075 |
| P-031 | How D-062 ("Bring meals to a neighbor") is read where the wording leaves room | Confirmed as D-076 |
| P-032 | How D-063 ("Invite a neighbor over") is read where the wording leaves room | Confirmed as D-077 |
| P-033 | Weekly goals after M1-C | Confirmed as D-078 |
| P-034 | Coordinate reference for the Maynard St. area | Confirmed as D-079 |
| P-035 | How mapped buildings are represented | Confirmed as D-080 |
| P-036 | The Maynard St. area's extent and exits | Confirmed as D-081 |
| P-037 | Record shapes for researched areas | Confirmed as D-082 |
| P-038 | Which historical records a scenario uses: those valid on its start date | Confirmed as D-083 |
| P-039 | A scenario may add fictional institutions to its area | Confirmed as D-084 |
| P-040 | Fictional floor plans for the mapped building types | Confirmed as D-085 |
| P-041 | Fictional residents' names come from an authored pool | Confirmed as D-086 |
| P-042 | The Maynard Street scenario | Confirmed as D-087 |
| P-043 | The interface's words about the place come from the area data | Confirmed as D-088 |
| P-044 | Maynard Street is the default game | Confirmed as D-089 |
| P-045 | What the building page shows for a documented building | Confirmed as D-090 |
| P-046 | Walks turn at the corner between two streets | Confirmed as D-091 |
| P-047 | How the view draws a researched area | Confirmed as D-092 |
| P-048 | The family record | Confirmed as D-093 |
| P-049 | How the main character takes orders and behaves when left alone | Confirmed as D-094 |
| P-050 | Conversations have an approach | Confirmed as D-095 |
| P-051 | Very hungry people end a conversation | Confirmed as D-096 |
| P-052 | A settling-in story | Confirmed as D-097 |
| P-053 | A simplified main screen | Confirmed as D-098 |
| P-054 | A skip simulates every minute | Confirmed as D-104 |
| P-055 | Life events and their rates | Confirmed as D-105 |
| P-056 | People who move away stay on record | Confirmed as D-106 |
| P-057 | Everyday happenings are data | Confirmed as D-107 |
| P-058 | Holidays | Confirmed as D-108 |
| P-059 | Talk of the news | Confirmed as D-109 |
| P-060 | A `timeline_event` record | Confirmed as D-110 |
| P-061 | How bills work | Confirmed as D-117 |
| P-062 | How same-sex couples come about | Confirmed as D-118 |
| P-063 | How steering by hand works | Confirmed as D-119 |
| P-064 | How D-114 works | Confirmed as D-120 |
| P-065 | What neighbors care about | Confirmed as D-121 |
| P-066 | Evenings with the family | Confirmed as D-122 |
| P-067 | Things to save up for | Confirmed as D-123 |
| P-068 | Seasons and gatherings | Confirmed as D-124 |
| P-069 | The whole screen is used | Confirmed as D-125 |
| P-070 | How the weather works | Confirmed as D-129 |
| P-071 | What the M2 release is | Confirmed as D-130 |
| P-072 | How going in works | Confirmed as D-131 |
| P-073 | How saves stay loadable | Confirmed as D-132 |
| P-074 | What goes on from day to day | Confirmed as D-133 |
| P-013 | Original: "Interiors are openly fictional… room layouts are typical-of-type designs marked `fictional`." Revised (rev. 1): modular fictional floor plans matched to documented exterior building types, kept distinct from verified exteriors | Revised wording confirmed as D-032 |

## Open questions

| ID | Question | Direction so far | Resolve when |
|---|---|---|---|
| Q-002 | **What are the boundaries of "Linden" for this game?** | Requires historical research: a sourced definition, or an explicit statement that the boundary is a design choice. One period definition to weigh: the streets the Sanborn index marks "at Linden" (finding F-051). | Before the map widens (M4) |
| Q-004 | **How long should a full playthrough be?** | Determine through playtesting. Under continuous time (D-013) this depends on speed settings and how players use fast-forward. First pacing observations of the M1-B week, from unattended runs and screenshots rather than a person playing, and the pacing questions they raise, are in [M1_PLAYTEST.md](docs/M1_PLAYTEST.md). | From M1 playtests onward |
| Q-006 | **How are the social realities of the 1950s represented?** | Research before implementing resident-generation rules. Do not model by assumption. | Before resident generation uses real patterns |
| Q-007 | **Household switching.** | Deferred until after the first playable (D-014). | After M1 |
| Q-008 | **Final art direction.** | M1 used plain placeholder art. The M1-P polish pass uses a working look drawn in code (P-023); the final direction is still open. | Before any public release |
| Q-009 | **Final commercial game title.** | Deferred. "The Neighborhood" is the working title; the project and folder are named "LindenSims". | Before any public release |
| Q-011 | **Source licensing.** Which maps and photographs may be reproduced, versus only consulted? | Settled for Library of Congress Sanborn images (D-067). Other sources: document rights and reproduction restrictions per source in [SOURCES.md](docs/research/SOURCES.md). | Ongoing; before any other source image is bundled |
| Q-016 | **Where do data files and saves live in an exported build?** | Built as P-075: data inside the app, saves in the per-user folder. | With P-075 |
| Q-019 | **What should the game's real music be?** | The current music is an original placeholder waltz generated by a script, with no claim to period authenticity. Period recordings raise rights questions (see Q-011); commissioned or original period-style music avoids them. | Before any public release |
| Q-020 | **Should the assistant push to GitHub directly, and should the repository be private?** | The assistant's GitHub connection can read `neighborhood-sim` but was refused write access (tested 2026-11-13). Access is granted through GitHub's app permissions, never by sharing a password or token in chat. A private repository works once access is granted. Until then the assistant commits locally and Derek pushes. | Derek's choice |
| Q-024 | **Who will read the sources of the 1950 events?** | All 24 are `probable`: read by Claude through automated summaries only. A person reading them could mark them verified. | Before any public release |

### Resolved questions

| ID | Question | Resolution |
|---|---|---|
| Q-025 | What does "release" mean: a tag, or also an app? | Both, as version 1.0: D-134 |
| Q-022 | Should same-sex couples appear, and how? | Yes, treated the same as everyone: D-112 |
| Q-023 | Should households have other bills? | Yes, heating and clothes: D-111 |
| Q-017 | How are the scenario's fictional residents named? | From an authored pool of plainly invented names: D-086 |
| Q-021 | How does the game use the validity of historical records? | A scenario uses those valid on its start date: D-083 |
| Q-001 | Which block of Linden is the first playable area? | The Oliver Street end of Maynard Street: D-037 |
| Q-003 | May documented business names be used? | Yes: D-010 |
| Q-018 | Should a player's order interrupt a conversation already under way? | Not for now; conversations play out: D-043 |
| Q-010 | Repository hosting and the iuvo template | Personal GitHub, not iuvonauts: D-011. Creating the repository is a pending task. |
| Q-012 | Who does archive work that cannot be done online? | Nobody for now; online alternatives: D-012 |
| Q-005 | May anchored history diverge? | Yes, player-driven, with the record immutable and divergences recorded: D-033 |
| Q-013 | What does "Godot's built-in testing capabilities" mean in practice? | Headless script execution, checks written in plain GDScript and process exit codes, wrapped in a small in-repo runner. Confirmed by running it on the pinned version: D-031 |
| Q-014 | Does M1 start on 1 January 1950 or on a spring date? | Calendar starts 1 January 1950; the first playable scenario starts in spring 1950: D-034 |
| Q-015 | May M1 be played on the fictional fixture? | Yes, as a temporary fallback, always identified as fictional: D-035 |

## Change log

| Date | Change |
|---|---|
| 2026-11-13 | File created. D-001–D-009 recorded from the project brief; P-001–P-013 proposed; Q-001–Q-012 opened. |
| 2026-11-13 | D-010 (business names allowed), D-011 (personal GitHub, not iuvonauts) and D-012 (online-only research for now) confirmed by Derek. Q-003, Q-010, Q-012 resolved. |
| 2026-11-13 | Initial design review applied. D-013 (continuous time; P-004's seasonal chapters not adopted) and D-014 (household-focused play) confirmed by Derek. P-001, P-002, P-003, P-007, P-008, P-009, P-011, P-012 approved and recorded as D-015–D-022. Seven architectural requirements recorded as D-023–D-029. P-005, P-010, P-013 revised and left as proposals. Q-013, Q-014 and Q-015 opened. Docs updated to match, including `CLAUDE.md`. |
| 2026-11-13 | Second design review applied. P-005, P-010, P-013 (revised wording) confirmed as D-030–D-032. Q-005, Q-014, Q-015 resolved as D-033–D-035. Engine pinned at Godot 4.7.2 (D-036). Q-013 resolved by running the test approach on the pinned version. M0 foundation built; see `docs/ROADMAP.md`. |
| 2026-11-13 | No new decisions. Sanborn sheets for Linden obtained through the Library of Congress data package; Q-001 and Q-002 notes updated with what they show. |
| 2026-11-13 | M0 review and M1 plan approved by Derek. D-037 (Maynard Street), D-038 (M1 in two parts), D-039 (area and scenario data), D-040 (exact saves) confirmed. Q-001 resolved. P-014 proposed. Q-016, Q-017, Q-018 opened. M1-A built; see `docs/ROADMAP.md`. |
| 2026-11-13 | M1-A reviewed by Derek: loop accepted (D-041). Activity bubbles, clearer event indication and placeholder background music added. Q-019 (music) and Q-020 (GitHub access) opened. P-014 and Q-018 still await an answer. |
| 2026-11-13 | Derek accepted the M1-A additions (D-044), confirmed P-014 as D-042, and resolved Q-018 as D-043. M1-B awaits his next steps and is not authorized. |
| 2026-11-13 | M1-A stabilized: save-file test fixed and the save contract made explicit (P-015 proposed). M1-B scope and order recorded as D-045; M1-B is not authorized. Stale test counts, hashes and status wording reconciled across documents; obsolete sections of `docs/M1_PLAN.md` labelled. Note: D-042 was recorded from Derek's message "p-014 is fine"; a later instruction asked for P-014 to stay proposed if unconfirmed, so this entry flags it for Derek to confirm that D-042 stands. |
| 2026-11-13 | Derek ran the checks on the Mac: all pass, hashes identical to Linux. D-042 confirmed to stand; P-015 confirmed as D-047; M1-B authorized (D-046). |
| 2026-11-15 | M1-B steps 1 to 10 implemented on the fictional fixture and committed one step at a time. Lasting choices made on the way are recorded as proposals P-016 to P-022, not as decisions. Step 11 (week playtest write-up and the M1 judgment) and the documentation reconciliation are outstanding; see `docs/HANDOFF.md`. |
| 2026-11-15 | No new decisions. Documents reconciled with what M1-B built. Pacing observations from unattended runs written up in `docs/M1_PLAYTEST.md` and linked from Q-004; the M1 judgment there is left for Derek. P-016 to P-022 still await him. |
| 2026-11-15 | Derek accepted M1 (D-048), confirmed P-016 to P-022 as D-049 to D-055, answered pacing questions 1 and 6 (D-056) and authorized a polish pass, M1-P (D-057). P-023 proposes its scope and working look. Q-008 updated. |
| 2026-11-15 | Derek accepted the new look (P-023 confirmed as D-058) and authorized "things to try this week" (D-059). |
| 2026-12-17 | Status review after a break. Derek approved milestone M1-C "Neighbors who matter" and a research track for Maynard Street (full-resolution Sanborn sheet 62; findings F-059 to F-065, all probable, with a confirmation worksheet). Proposals P-024 to P-029 recorded for M1-C; none implemented. |
| 2026-12-17 | Derek confirmed P-024 to P-029 as D-060 to D-065, confirmed the Maynard Street readings in general (D-066) and accepted best-effort answers to the worksheet questions, including reproduction of Library of Congress Sanborn images (D-067, Q-011 settled for that source). M1-C steps 3 to 8 authorized. |
| 2026-12-17 | M1-C steps 3 and 4 built (D-060, D-061, D-064). P-030 records how their wording was read where it left room; it awaits Derek. |
| 2026-12-17 | M1-C steps 5 and 6 built (D-062, D-063). P-031 and P-032 record how their wording was read; they await Derek. |
| 2026-12-17 | M1-C step 7 built: new weekly goals and raised thresholds, P-033. |
| 2026-12-17 | M1-C step 8: the week measured and the new reference hashes recorded (README, `docs/HANDOFF.md`); `docs/M1_PLAYTEST.md` §5 compares it with M1-B. M1-C is built; its judgment and P-030 to P-033 await Derek. No new decisions. |
| 2026-12-17 | Derek accepted M1-C (D-068) and authorized M1-D, Maynard Street as historical data and the game's setting (D-069). P-030 to P-033 still open. |
| 2026-12-17 | M1-D part 1: the Maynard St. area entered as historical data (no scenario yet). Findings F-066 to F-070 (scale, orientation, measured outlines; not checked by a person). Proposals P-034 (coordinate reference), P-035 (building representation), P-036 (area extent and exits) and P-037 (record shapes, findings rule in the validator) recorded; Q-021 (use of validity intervals) opened. |
| 2026-12-17 | M1-D part 2 step 1: P-038 (a scenario uses the historical records valid on its start date; answers Q-021) and P-039 (a scenario may add fictional institutions to its area) proposed and built. |
| 2026-12-17 | M1-D part 2 step 2: P-040 (fictional floor plans for `dwelling` and `store`, checked against the footprint) proposed and built. |
| 2026-12-17 | M1-D part 2 step 3 (line added 2026-12-18): P-041 (an authored name pool) and P-042 (the Maynard Street scenario) proposed and built. |
| 2026-12-18 | M1-D part 2 step 4: Maynard Street is the default game with honest wording everywhere and the building page shows the historical record. Proposals P-043 (place wording from the area data; four descriptive fields on the area record), P-044 (Maynard default, `--scenario` for development, saves load with their own scenario) and P-045 (the documented building page and its sketch). |
| 2026-12-18 | M1-D part 2 step 5: the map view draws the Maynard St. area (P-047) and walks between the two streets turn at the corner (P-046, a simulation change that leaves every fixture hash unchanged). |
| 2026-12-18 | M1-D part 2 step 6: runs and hashes recorded (README, `docs/HANDOFF.md`), the Maynard unattended week written up in `docs/M1_PLAYTEST.md` §7; M1-D is built and its judgment (§8) and P-030 to P-047 await Derek. No new decisions. |
| 2026-12-22 | Derek asked for playability to be redesigned around one main character whom the player creates, with the family starting at 62 Maynard St. (D-070 to D-073; D-014 superseded in part). P-048 to P-053 hold the details. No judgment of M1-D was given beyond that it was confusing to play. |
| 2026-12-22 | M1-E, the simulation half, built: P-048 to P-052. The choices made where the specification left room are written into [MAIN_CHARACTER.md](docs/MAIN_CHARACTER.md) §3 to §5; among them, the first day is a day off for moving in, Maynard Street starts at 07:00, and a family whose wages do not cover rent and food gets the difference. New reference hashes in the README. |
| 2026-12-22 | M1-E, the screen, built (P-053): one calm screen that follows the main character, one action menu, one panel at a time. Choices made are in [MAIN_CHARACTER.md](docs/MAIN_CHARACTER.md) §6 "As built"; among them, Fixture Street and older saves are given a main character when shown, and the things to try, postcard view, mini-map and Tab selection are gone from the screen. |
| 2026-12-22 | M1-E, the feel (part of P-053): the clock slows while the main character walks and quickens while they are busy, and an order given partway through a minute's walk turns them where they are seen to be. Detail in [MAIN_CHARACTER.md](docs/MAIN_CHARACTER.md) §6 "As built". Reference hashes unchanged. |
| 2026-12-22 | Derek played and accepted M1-E (D-074) and confirmed P-030 to P-053 as D-075 to D-098. Q-017 and Q-021 resolved. No proposals are open. M2 is not authorized. |
| 2026-12-22 | First stage of M2 authorized by Derek (D-099) with four answers (D-100 to D-103), and built: time skips, life events, everyday happenings and 24 real events of 1950. Proposals P-054 to P-060; questions Q-022 to Q-024 opened. Detail in [YEAR.md](docs/YEAR.md). |
| 2026-12-23 | Derek confirmed P-054 to P-060 as D-104 to D-110, asked for bills (D-111) and for same-sex couples treated the same as everyone (D-112). Both built; their details are P-061 and P-062. Q-022 and Q-023 resolved. |
| 2026-12-23 | Derek asked to move the main character with the arrow keys (D-113). Built; the details are P-063. |
| 2026-12-28 | After a second playability review Derek approved four quick fixes and "make friendship yours" (D-114). Built; the details are P-064. |
| 2026-12-28 | Derek accepted D-114 as built and authorized the review's other suggestions and a fix for full screen (D-115). Built; the details are P-065 to P-069. |
| 2026-12-29 | Derek confirmed P-061 to P-069 as D-117 to D-125 and asked for weather, a fix for the title screen's fence, and work towards a milestone release (D-116). Weather built (P-070); the release proposed (P-071, Q-025, [RELEASE_M2.md](docs/RELEASE_M2.md)). |
| 2026-12-31 | Derek asked for inside views everywhere, saves that do not depend on the version, and more happening from day to day (D-126 to D-128). Built; the details are P-072 to P-074. New games have a seed of their own; the tools, the tests and the self-check keep 1950. |
| 2026-12-31 | Derek confirmed P-070 to P-074 as D-129 to D-133 and made this version 1.0, with an app (D-134). The app built (P-075). Q-025 resolved. |
