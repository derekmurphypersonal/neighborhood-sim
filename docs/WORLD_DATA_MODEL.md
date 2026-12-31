# World Data Model

Status: updated 2026-12-17 for M1-D part 1 (the researched Maynard St. area; field provenance and the findings rule as built, P-034 to P-037); earlier updated 2026-11-15 for M1-B steps 1 to 10; checked 2026-12-17 (the M1-P polish pass added no data shapes); updated 2026-12-17 for M1-C (new tuning values, the action fields `meals` and `other_id` uses, new event types, the saved invitation). Confirmed: layer separation (D-020), provenance (D-019), geometry independent of presentation (D-016), historical identity apart from simulation state (D-023), provenance-preserving divergence (D-024), fictional interiors (D-032), date-of-birth aging (D-030), player-driven divergence (D-033), area and scenario data (D-039), exact saves (D-040). Also confirmed: plain-dictionary records with no fractional numbers (D-042). Sections 13 and 14 describe what is built, including shapes introduced in M1-B under proposals P-016, P-017 and P-019, since confirmed as D-049, D-050 and D-052; the rest is the agreed design, of which only part exists in code. See [DECISIONS.md](../DECISIONS.md).

## 1. Layers *(confirmed, D-020, D-023)*

World data is kept in four separate authored layers, plus generated simulation state.

| Layer | Directory | Contents | Changes at runtime? |
|---|---|---|---|
| **Historical** | `data/historical/` | Streets, parcels, buildings, establishments, institutions, timeline events, pattern tables. Every record has provenance. | Never |
| **Fiction** | `data/fiction/` | Authored game content: interior floor-plan modules, name pools, interaction definitions, invented events, trait and goal definitions | Never |
| **Tuning** | `data/tuning/` | Numbers that shape play: need rates, event chances, prices where unsourced. Each value labeled `sourced` or `gameplay_tuned`. | Never |
| **Dev fixture** | `data/dev_fixture/` | A made-up street for development before research is ready (D-022). Everything `placeholder`. | Never |
| **Simulation state** | (in memory; saved to save files) | Residents, households, relationships, jobs, business state, the life-event log, divergences | Constantly |

**Historical identity is immutable; simulation state is mutable** (D-023). The historical layer says what a place *is* according to the record. Simulation state says what is *happening* there in this playthrough. State refers to historical records by ID and never copies or alters them. Nothing the player or the simulation does can write to `data/historical/`.

Files are JSON, each of the form `{"layer": "<layer>", "records": [...]}`, where the layer must match the directory *(implemented and enforced by the validator)*. A fixture file must also declare `"fictional": true` with a notice, and may not contain the real place names (D-035). One file per entity type per area (for example `data/historical/areas/maynard_street/buildings.json`), so a research change shows up as a small, reviewable diff.

## 2. Provenance *(confirmed, D-019)*

Every record in the historical layer includes:

```json
"provenance": {
  "status": "verified | probable | hypothesis",
  "sources": [
    { "source_id": "S-...", "locator": "vol., sheet, page or issue date", "finding_id": "F-..." }
  ],
  "reasoning": "required when status is hypothesis",
  "entered_by": "who",
  "entered_on": "YYYY-MM-DD"
}
```

Rules, enforced by a validation tool ([ARCHITECTURE.md §6](ARCHITECTURE.md)):

- A record in `data/historical/` must have `status` of `verified`, `probable` or `hypothesis`, and at least one source whose `source_id` exists in [research/SOURCES.md](research/SOURCES.md).
- `hypothesis` requires `reasoning`.
- Records in `data/fiction/` carry `"status": "fictional"`. Records in `data/dev_fixture/` carry `"status": "placeholder"`. Neither status may appear in `data/historical/`.
- Tertiary sources may not be the only source for a record.
- Provenance can be attached to an individual field when one attribute is less certain than the rest of the record. *(As built, P-037.)* A record's `field_provenance` is an object with one provenance block per field, keyed by the field's name; each block follows the same rules as the record's own. The record's `provenance` then speaks for everything not listed there.
- *(As built, P-037.)* Each source entry names the finding it rests on (`finding_id`), and every historical record, and every field block, must cite at least one finding logged in [research/FINDINGS.md](research/FINDINGS.md) (CLAUDE.md rule 4). Optional text fields: `read` (who read it, how and when), `note`.

Status meanings are defined in [HISTORICAL_RESEARCH_PLAN.md §2](HISTORICAL_RESEARCH_PLAN.md).

## 3. Space *(confirmed, D-016)*

Geometry is stored in **feet in a local flat coordinate system**, with an origin and orientation documented per area and tied to a real-world reference point. Tiles, pixels and isometric projection belong to the presentation layer. This keeps map research valid whatever the art style becomes, and matches how the main map source is drawn.

- A **point** is `[x_ft, y_ft]`.
- A **polygon** is a list of points, counter-clockwise.
- Each area file records how its coordinates were derived (which sheet, how georeferenced) in its own provenance.

## 4. Time validity

The neighborhood changes over the decade, so every historical entity that can change carries a validity interval:

```json
"valid": { "from": "1950-01-01", "to": null, "from_precision": "before_start", "to_precision": "unknown" }
```

- `from` / `to` are dates; `null` for `to` means "through the end of 1959 as far as known".
- Precision says how well the date is known: `exact`, `month`, `year`, `between_sources`, `before_start`, `unknown`.
- *(As built, P-037.)* With `between_sources`, the date is that of the earlier source (the last one showing the earlier state), and `from_bounds` or `to_bounds` gives both sources as text (`after`, `by`), so no year is invented. With `before_start`, `from` is 1950-01-01.
- When an entity changes rather than appears or disappears, that is a new record with its own interval, linked to the old one by `replaces`.

This lets the continuous calendar ask "what does the record say was at this address on this date?" for any day of the decade.

## 5. Historical entities

Minimal fields; all also have `id`, `provenance`, and where applicable `valid`. None of these change during play.

**Area** — a researched unit, initially one block. `name`, `boundary`, `coordinate_reference`.

**Street** — `name`, `centerline`, `width_ft`, `surface` if documented.

**Parcel** — `boundary`, `street_address_numbers`, `street_id`.

**Building** — the **exterior** only: `parcel_id`, `footprint`, `stories`, `construction` (as mapped), `building_type` (single-family, two-family, multi-family, store, store-with-dwellings, church, school, factory, garage…; the list is set by what the sources show), `units` (number of dwelling units, if documented), `mapped_use`. No interior information is stored here (§7).

**Establishment** — a documented business or organization at a place and time. `name` (as documented; allowed by D-010), `category`, `building_id`, `unit` if any, and its documented dates as the validity interval. Proprietors and staff are not recorded here; they are fictional and live in simulation state.

**Institution** — school, church, station, fire house, club. Like an establishment, with `institution_type` and any documented schedule, each with its own provenance.

**TransitService** — a documented route or line with stops and service level, valid over an interval.

**TimelineEvent** — a documented dated event. `date` and precision, `category` (`fixed` or `anchored`, per D-018), `scope`, `summary`, `effects` (data changes or simulation hooks it triggers).

**PatternTable** — a distribution used to generate fictional residents. `describes`, `geography`, `as_of`, `method`, `values`, and provenance. See [HISTORICAL_RESEARCH_PLAN.md §5](HISTORICAL_RESEARCH_PLAN.md).

**OffMapPlace** — a destination outside the playable area. `name`, `kind`, how it is reached.

## 6. Simulation entities

Generated and mutable. None of these make historical claims.

**Person** — `id`, `given_name`, `family_name`, `sex`, `birth_date`, `traits`, `needs`, `skills`, `goals`, `household_id`, `occupation` (job or school reference), `health` (simple), `memories` (references to life events), `alive`, `location`, `detail_level`.

- **Age and life stage are not stored.** They are computed from `birth_date` and the current date (D-030).
- `detail_level` is `close`, `routine` or `abstract` ([TIME_AND_LIFECYCLE.md §3](TIME_AND_LIFECYCLE.md)). At `close`, `location` is a position and `needs` are tracked minute by minute. At coarser levels, `location` is a place or "off-map" and needs are summarized. Everything else on the record is the same at every level.

**Household** — `id`, `members` with roles, `dwelling` (building + unit), `tenure`, `funds`, `recurring_income`, `recurring_expenses`, `formed_on`, `dissolved_on`, `player_controlled` (true for exactly one household, per D-014).

**Relationship** — directed pair `from_person`, `to_person`, `kinds`, `affinity`, `familiarity`, `history` (references to life events).

**Job** — `employer` (establishment, institution or off-map place), `title`, `wage`, `schedule`, `holder`.

**BusinessState** — the simulated side of an establishment: `establishment_id`, `owner` (person), `staff`, `finances`, `reputation`, `status` (operating, struggling, closed), `divergence_id` if its fate has departed from the record.

**DwellingOccupancy** — which household occupies which unit over which dates.

**InteriorAssignment** — which fictional floor plan a building uses in this world (§7).

**LifeEvent** — `date`, `type`, `participants`, `place`, `cause`, `importance`. Logged at every detail level. Feeds memories, summaries of skipped time, relationship histories and the end-of-decade retrospective.

**Divergence** — see §8.

## 7. Interiors *(confirmed, D-032)*

Exteriors are verified history; interiors are fiction. The data keeps them apart in three steps.

1. **Floor-plan modules** live in `data/fiction/interiors/`. Each module is a fictional layout (rooms, doors, stairs, fixture positions) designed for one **exterior building type**, with the range of footprint dimensions and number of stories it suits. Every module carries `"status": "fictional"`. A module may note what general evidence informed it, but that never makes it historical.
2. **Assignment.** A building gets an interior by matching its documented `building_type`, `footprint` and `stories` to a suitable module. The match is stored as an `InteriorAssignment` (building ID, module ID, any fitting adjustments), chosen deterministically from the seed or authored by hand.
3. **Separation.** The historical `Building` record is never given interior fields. Anything shown to the player about a building's documented facts is drawn from the historical record; the interior is always identified as invented.

If a real floor plan for a specific building were ever found and its use decided on, it would enter through the normal research workflow as a historical record with provenance, not by editing a fictional module.

## 8. Divergence *(confirmed requirement, D-024)*

*(Player-driven divergence confirmed, D-033.)* When play departs from an anchored historical record, the historical record stays exactly as it is and a **Divergence** is added to simulation state:

```json
{
  "id": "dv_...",
  "historical_ref": "es_...",
  "documented": {
    "summary": "what the record says happened, and when",
    "provenance_ref": "the historical record's own provenance: status and sources"
  },
  "actual": { "summary": "what happened in this playthrough", "date": "YYYY-MM-DD" },
  "cause": ["le_...", "le_..."],
  "player_driven": true
}
```

- `documented` points to the same sources as the historical record, so the player (and a developer) can always see what the evidence says, even after the simulated world has gone another way.
- `cause` lists the life events that led to the divergence.
- Fixed history cannot diverge and never has a Divergence.
- The validity interval of the historical record is unchanged. Whether the place is operating *in this playthrough* is answered by simulation state; what the *record* says is answered by the historical layer. The two questions are always asked separately.

## 9. Identity and references

- IDs are stable strings with a type prefix: `st_`, `pc_`, `bd_`, `es_`, `in_`, `ev_`, `pt_` for historical; `p_`, `hh_`, `job_`, `le_`, `dv_` for simulation; `fp_` for floor-plan modules.
- Historical IDs never change once committed; saves refer to them.
- Simulation IDs are generated deterministically from the seed (D-025).

## 10. Dates

A single date type is used everywhere: a calendar date plus minutes since midnight, convertible to a day index counted from 1950-01-01 (day 0, a Sunday). See [TIME_AND_LIFECYCLE.md §1](TIME_AND_LIFECYCLE.md).

## 11. Saves

A save contains the seed and generator states, the current date-time, the full simulation state including the life-event log and divergences, and the version of each data layer it was created against. Historical data is not copied into saves. **What version wrote a save is written down and never looked at (D-127):** see `game/sim/io/save_mender.gd`. Whoever adds a field gives it a default in `records.gd` or in its system's `fresh()`, and old saves need nothing else. JSON to begin with; compactness is a later concern.

## 12. Privacy rule for data

No file in this repository contains the name of a real private individual taken from a census sheet, directory or similar record. Documented establishment names are allowed as recorded (D-010), including those that contain a personal name; the people behind them are not recorded.

## 13. Areas and scenarios as built *(confirmed, D-039)*

**An area** is a directory of JSON files holding the place. Record types, with coordinates in feet:

| Type | Fields |
|---|---|
| `street` | `id`, `name`, `centerline` (list of points), `width_ft` |
| `lot` | `id`, `boundary` |
| `building` | `id`, `lot_id`, `footprint`, `stories`, `building_type`, `label` |
| `exit` | `id`, `point`: where residents leave the playable area for work or school |
| `institution` | `id`, `building_id`, `name`, `kind` (the fixture has one, `store`), `hours`: for each of `weekday`, `saturday` and `sunday`, `[open, close]` in minutes after midnight, or `null` when closed. A building other people may enter during opening hours (P-017). |

- The placeholder area is `data/dev_fixture/areas/fixture_street/`; its file declares `"fictional": true`, a notice and an `area_name`, and every record is `placeholder`. It has five houses, one store building, and an institution record for the store, "Fixture Store", all invented.
- An institution is area data because a real one would be documented with the place: a researched area would give it sourced provenance like any other record. The fixture's store is a placeholder and documents nothing.
- A researched area is `data/historical/areas/<name>/`, same record types, each record with sourced provenance. One exists: the Maynard St. area, below.
- **Doors and fronts are derived, not authored.** On loading, each building gets a "door" (middle of the footprint edge nearest the street) and a "front" (the point on the street edge opposite it). These are walking aids computed from the footprint and street line. They are not historical claims and are not stored in the data, so a researched area needs nothing beyond what a map shows. Where two streets cross, a walk from one to the other turns at the corner (P-046), also derived, not authored.
- On loading, feet become whole inches.

### The Maynard St. area *(built at M1-D part 1; shapes confirmed as D-079 to D-082, from P-034 to P-037)*

`data/historical/areas/maynard_street/` holds the Oliver St. end of Maynard St., Linden, as drawn on Sanborn sheet 62 of the volume corrected to March 1951, with the changes shown on the 1957 sheet. It is loaded by the same loader as the fixture (`WorldLoader.load_area`, or through a scenario that names it); the scenario `maynard_street_spring_1950` uses it and is the game New game starts (P-044).

| File | Records |
|---|---|
| `area.json` | header `area_name`; one `area` record (`name`, `boundary`, `coordinate_reference`, `contents`); three `exit` records |
| `streets.json` | `st_maynard` (40 ft printed), `st_oliver` (40 ft printed) |
| `lots.json` | 22 `lot` records: rows N1–N10 (block 24) with the vacant lot between N9 and N10, S1–S10 (block 25; 67 and 73 share one outline), the 1957 lot of No. 63 (`replaces` the two 1951 vacant lots), and the store lot at 178 Oliver St. (block 27) |
| `buildings.json` | 25 `building` records: 16 dwellings (including No. 63, from 1957), 8 garages, the store at 178 Oliver St. |

**Coordinate reference (P-034).** Feet. Origin: where the centre lines of Maynard St. and Oliver St. cross, as drawn. x runs along the Maynard centre line away from Oliver St.; y is 90 degrees anticlockwise from x, across Maynard St. toward block 25. Block 24 lots lie at y about −20 to −101, block 25 lots at y about 20 to 100, Maynard St. from x 0 to about 495, and the store lot at x about −20 to −118. Pixels of the 1951 image become feet with 3.110 px per ft along the sheet's horizontal (its scale bar) and 2.905 px per ft along its vertical (Maynard St.'s printed width), F-066; the frame is tied to the corner as drawn, not to a modern survey. On the sheet's own north arrow, x points roughly north and block 24 is on the east side (F-066).

**Extra fields used here (P-035, P-037).** Every record may carry `valid` and `field_provenance`.

| Type | Fields beyond §13's table |
|---|---|
| `street` | `names_as_printed` |
| `lot` | `sanborn_block`, `street_id`, `street_address_numbers` (as printed, possibly empty), `old_numbers`, `label_as_printed` and `label_meaning` ("A1", "J.": meaning unknown), `replaces` |
| `building` | `mapped_use` (the map's letter, e.g. "D (dwelling)"), `stories` (whole stories), `half_story`, `stories_as_printed`, `construction` (`frame`, `concrete block`, `metal-clad frame or iron`, or `null` when not read), `roof` (`composition`, `non-combustible`, `shingle`), `porches` (sides with a dashed outline; field-level `hypothesis`), `mapped_details` (text: parts of the outline not in the footprint) |
| `area` | `name`, `boundary` (a design choice, P-036), `coordinate_reference`, `contents`; *(P-043)* for the interface, `short_name` ("Maynard St., Malden"), `mapped_from` ("the 1951 Sanborn map"), `mapped_from_full` (the sheet and volume in full) and `credit_line` (the source's credit line, D-067). `Area.area_record` keeps the record as read; `view/describe.gd`'s `place()` builds every on-screen statement of what the place is from these fields and the `fictional` flag. |

`building_type` is as mapped: `dwelling`, `garage` or `store`. The footprint is the largest axis-aligned rectangle inside the solid outline of the main block (P-035). There is no `institution` record: the store's name, trade and hours are not documented. A scenario that needs the store enterable adds a fictional `institution` record of its own (P-039, below). Building labels are addresses as printed ("66 Maynard St.") or descriptions ("Store, 178 Oliver St."; "Garage (lot marked "A1")"), never invented names.

**Statuses.** Record-level `verified` for readings Derek confirmed (D-066): use, stories, construction, roof, numbers. Field-level `probable` for every measured geometry and for each medium-confidence element; `hypothesis` for porches and for presence on the game's start date (every record shown in March 1951 has `valid.from` 1950-01-01, `before_start`, as a hypothesis). Dated changes: No. 63 and its lot from `between_sources` (after March 1951, by 1957); the "A1" garage to `between_sources`; the "J." garage's end is unknown.

**Which records a game uses (P-038, answers Q-021).** A scenario's world holds only the area's records valid on the scenario's `start_date`: from `from` (inclusive) to `to` (exclusive, `null` for not ended); a start dated `between_sources` counts as not yet begun and an end dated so as not yet ended. A spring 1950 game therefore has the two vacant lots and the "A1" garage, and not No. 63 or its 1957 lot. Records whose presence then is a `hypothesis` are used, and the building page says so. `WorldLoader.load_area(path)` with no date loads every record (for checking data); the validator checks that `valid` dates and precisions are readable.

**A scenario** is one file in `data/fiction/scenarios/`, always `fictional`:

| Type | Fields |
|---|---|
| `scenario` | `id`, `title`, `area` (path under `data/`), `start_date`, `start_minute`, `default_seed`; optionally `main_character_id` (D-071), a person of the player's household: with one, the player plays that person |
| `household` | `id`, `name`, `home_id` (a building in the area), `funds_cents`, `weekly_rent_cents`, `other_weekly_income_cents` (income not from work, paid on Fridays), `pantry_meals` (meals in the house at the start), `player_controlled` (exactly one). Money fields are whole numbers, zero or more. |
| `person` | `id`, `given_name`, `family_name`, `birth_date`, `household_id`, `schedule_id`, `traits`; optionally `workplace_id` (a building in the area, for a job on the street itself) and `daily_wage_cents` (earned for each day actually worked); *(P-048)* `sex` (`female` or `male`) and `look` (whole numbers `skin`, `hair`, `hair_color`, `clothes`), which only the view reads, and for the player's family `role` and `job_id`. The Maynard St. scenario gives everyone a `sex` and `look`; the fixture gives none. |
| `interior_assignment` | `id`, `building_id`, `floor_plan_id`: which fictional floor plan a building uses in this scenario (P-017). The loader refuses a plan whose `for_building_types` does not include the building's type. |
| `institution` | *(P-039)* Same fields as an area's institution (`building_id`, `name`, `kind`, `hours`), `"status": "fictional"`. Laid over a building of the area whose business the record does not document, so that it can be entered; the building record is unchanged. The loader refuses one in an unknown building, in a building where the area already has an institution, or with hours that are not a value or `null` for each kind of day (`[open, close]` whole minutes, open before close). |

Every wage, rent, starting sum and pantry figure in a scenario is invented for play and is never presented as historical (P-019).

The fixture scenario, `fixture_street_spring_1950`, has five households and seventeen residents, starts on Monday 3 April 1950 at 06:00 with seed 1950, and assigns the one floor plan to the player's home.

**Schedules** (`data/fiction/schedules.json`) have three day plans (P-016): `weekday` (Monday to Friday), `saturday` and `sunday`. Each plan gives `wake` and `bed` times, an optional `away` period (`kind` work or school, `leave` and `back` times), and optional `meals`, fixed household mealtimes (every fixture schedule has Sunday dinner at 13:00). A schedule may also be `housebound`, for the very young. Times are minutes after midnight. They are game design, not historical claims.

**Floor plans** (`data/fiction/interiors/floor_plans.json`, D-032) are records of type `floor_plan`: `id` (prefix `fp_`), `name`, `for_building_types`, `fits_ft` (the footprint size it suits), and `rooms`, each with `id`, `name`, `kind` (`kitchen`, `bedroom`, `living`, or another kind no action uses yet) and `rect_ft` (`[x, y, width, depth]` in feet from the footprint's south-west corner). Every plan is `fictional`. *(P-040)* A plan may say `front_side` (`x_max`, `y_max`, `y_min`…: the side of the plan its front rooms are on) and carry a `note`; the loader refuses an assignment whose rooms do not all lie inside the building's footprint, measured from its low-x, low-y corner. Six plans exist: a family house (23 × 27 ft, front at high y, for No. 62; M1-E), the fixture's small house (30 × 40 ft, for `single-family` and `two-family`); for `dwelling`, a two-story house's main rooms (24 × 28 ft, front at high y) and a small house (20 × 22 ft, small enough for every dwelling on the Maynard St. map, front at high y or at low y); and for `store`, a corner store's ground floor (32 × 21 ft, front at high x). Each shows one floor (a two-story house's main rooms drawn as one). On loading, room rectangles become whole inches in world coordinates.

**Jobs** (`data/fiction/jobs.json`, P-048) are records of type `job`: `id` (prefix `job_`), `name`, `note` (its hours in words), `schedule_id`, `daily_wage_cents`, `min_age`, `max_age` and `choice` (false for school and the very young, which come from age). They are generic and invented, name no employer, and are offered to everyone of the age. The validator checks the fields and that every age from 0 to 95 has one; the loader checks the timetable.

**The player's family** is not data in the repository but a record made by the player ([MAIN_CHARACTER.md](MAIN_CHARACTER.md) §3). `game/sim/family.gd` checks it and puts it into a copy of the world in place of the scenario's player household.

**Story steps** (`data/fiction/story/settling_in.json`, P-052): one `chapter` (title, day titles, what follows it), `step` records (`day` 1 to 7, `suits`, `done` with a `rule`, `target`, `title`, `why`, and `how` with a wording for each situation, `now` always), `suggestion` records of the same shape without a day (`goal` names the weekly goal it comes from, `after` a step whose day it waits for) and one `free_time`. The rules, targets and words in braces are those `game/sim/reports/story.gd` knows; the tests exercise them all.

**Tuning** (`data/tuning/daily_life.json`, `data/tuning/economy.json`) holds the hour and length of an invited neighbor's visit and the time after which an invitation is for the next day (D-063), the meals carried and regard gained by "Bring meals to a neighbor" (D-062), the age from which a resident counts as an adult (`adult_min_age`), the rates and thresholds for needs, talking and idle choices, the regard thresholds for Friend, Friendly and Unfriendly that both the simulation and the interface use, and how regard weights the choice of whom to call on, talk with in the street and sit out beside (D-060), and the invented meal price, pantry levels, shopping time, minimum shopping age and the minutes of work that count as a day worked. Every value is labelled `gameplay_tuned`.

**Replacing the fixture with Maynard Street** means adding the area files and a scenario that names that area and places households in its buildings. No simulation code changes; a test guards this.

### Real events, happenings and newcomers *(built at M2's first stage; confirmed, D-107, D-110)*

- **`timeline_event`** (`data/historical/timeline/<year>.json`): `date`, `date_precision` (`exact`, `month`, `year`), `shown_on` (the day the game shows it) and, if that differs, `shown_note` saying so; `scope` (Malden, Boston, New England, the country), `headline` and `text` in the game's own words, `talk` (how neighbors refer to it) and `talk_days`, `holiday`, `effects`. Provenance as for every historical record. `effects` are `day_off`, or `stay_in`, `lights_out` or `dim_sky` with `from_minute` and `to_minute`; a record with effects needs `field_provenance.effects` with status `hypothesis` and its reasoning. The validator checks all of this, and that nothing is shown before it happened.
- **`happening`** (`data/fiction/life/happenings.json`): `title`, `text`, `needs` (who must be there: `child`, `school_child`, `neighbor`, `job`), `months`, and two or three `options` with `label`, `hint`, `after` and `effects` (`money` in cents, `meals`, `fun`, `company`, `rest`, `regard_other`, `regard_neighbor`, `regard_family`). `{child}` and `{neighbor}` stand for names. The last option is the one taken if the player does not answer, and costs nothing. An option may have `needs: "friend"` (never the last one); it is offered only to someone with a friend, and may use `{friend}` and `regard_friend` (P-064).
- **`favor`** (`data/fiction/life/favors.json`, P-064): the same shape, asked at the door by a friend, who is `{neighbor}`; no `needs` or `months`.
- **`interest`, `hope`, `worry`** (`inner_lives.json`, P-065): `ages`, `needs` (`works`, `children` or none), `told`, and `name` with two `lines`, or `about` with two `steps` and an `end`; `{name}` is the resident.
- **`supper`** (`family_talk.json`) and **`request`** (`requests.json`) (P-066): a line with `{teller}`, who can tell it, months, and whether only on a school day; a happening with `{member}` as the one who asks.
- **`thing`** (`things.json`, P-067): `name`, `price_cents` (invented), `why`, `after`, `effects`, `months`.
- **`street_event`** (`street_events.json`, P-068): `on` (nth weekday of a month, a date, or the first snow), `from`, `until`, words, a `look`, and `effects`.
- **`incident`** (`incidents.json`, P-074): a happening (`title`, `text`, `options`) with `who` (one or two of `child`, `adult`, `older`, `anyone`, `keeper`), `where` (`front`, `road`, `store`, `in_store`), `from`, `until`, `minutes`, `months`, `weather` (`any`, `dry`, `rain`, `snow`), `crowd`, `look` (what is drawn), `seen` and `doing` (what is said of it), `alone` (`text`, and `between`: what it does to the regard of the two for each other), `leads` (`id`, `days`, `percent`) and `only_after`. An option may have `between` and `leads`. `{neighbor}` is the first of the two and `{second}` the other, here and in arcs; the effect `regard_second` is for the second, and `hunger` feeds.
- **`arc`** (`arcs.json`, P-074): `two`, `months`, `first`, and `steps`, each a happening whose options may name the `next` step and in how many `days`. The validator checks that every step can be reached.
- **`pastime`** (`pastimes.json`): `doing`, `where` (`outdoors`, `play`, `indoors`), `room`, `ages`, `months`, `weather`, `from`, `until`, `minutes`, `holds` (what is drawn in the hands).
- **`room_notes`** (`room_notes.json`, P-072): lines for one `kind` of room.
- A happening may have `from` and `until`, the minutes of the day between which it can be asked.
- **`newcomers`** (`data/fiction/life/newcomers.json`): a household with its `persons`; `partner` is the place in the list of a person's husband or wife, or -1. `names_baby` in the same file holds names for babies.
- A **scenario** switches these on with `"life_events": true` and `"timeline": "historical/timeline"`, and household bills with `"household_bills": true` (P-061, logged as `bill_paid` with `bill` "heating" or "clothes", `paid_cents`, `short_cents`); `partner_id` on two persons makes them a couple.

## 14. Simulation records and saves as built *(confirmed, D-040, D-042)*

Record shapes are defined in one file, `game/sim/state/records.gd`. Differences from the design in §6, to be reconciled when the design is next revised:

- **Person** stores `birth_day` (a day index) instead of a date; holds `needs` (hunger, rest, company and fun, each 0 to 100,000), where they are (`at`: inside a building, outside at `x`, `y` in inches, or off the map; `place_id`; and `spot`, the room they are in where the building has an interior), `schedule_id`, `workplace_id`, `daily_wage_cents`, `worked_minutes_today`, `sex`, `look`, `role`, `job_id` (P-048; empty where the scenario gives none and in older saves), `last_set_meal_day` (so a fixed meal is eaten once), the current `action`, and queued `orders`. No skills, goals, health or memories yet.
- **Household** holds `home_id`, `member_ids`, `funds_cents` (never below zero), `weekly_rent_cents`, `rent_owed_cents` (unpaid rent carried forward), `other_weekly_income_cents`, `wages_due_cents` (earned, paid on Friday), `pantry_meals`, `last_empty_pantry_day` and `player_controlled`. The design's recurring income and expenses (§6) are, for now, rent, other income, wages by attendance and groceries.
- **Action** records what a person is doing: `kind`, `source` (schedule, need, errand, idle, player, social), `where`, `place_id`, target point, path, start and end, `other_id` (the other person in a conversation or in children's play together, the Friend sat out beside, or the child gone to play beside; D-060, D-061), `room_kind` (the kind of room it is done in), `meals` (meals being carried to a neighbor, D-062), `approach` (how the main character talks: `chat`, `ask` or `joke`; P-050), and `resume` (for a conversation, the action it interrupted, to be taken up again; P-018).
- **Relationship** is one record per pair holding both directions (`a_to_b`, `b_to_a`, each -100 to 100), `familiarity`, `kin`, and a `history` of event numbers.
- **Life events** carry a running `id`, `day`, `minute`, `type` and `importance`, plus fields for their type. Types logged now: `birthday`, `conversation` (with `play: true` when two children played side by side, D-061; older saves lack the field and it reads as false), `payday`, `rent_paid`, `shopping`, `missed_work`, `empty_pantry`, `household_short_of_money`, `order_failed` (reason `closed`, `away`, `asleep`, `busy` or `meals`), `helped_neighbor` (helper `person_id` and their `household_id`, `helped_household_id`, `meals`; D-062), and for an invitation (D-063, each with the inviter's `person_id` and `household_id` and the `guest_id`): `invitation` (`visit_day`, `visit_minute`), `invitation_declined` (`reason`: `away`, `asleep` or `falling_out`), `guest_arrived` (`meal`), `visit_hosted` (`host_ids`, `minutes`). The hour's talk with each host is a `conversation`. Since M1-E a `conversation` also has `approach` and `outcome` (`well`, `fine`, `flat`; both `""` when the main character did not choose, or was not in it), and for the main character only there are `moved_in` (`person_id`, `household_id`, `place_id`), `asked_family` (`person_id`, `other_id`, `request`) and `main_did` (`person_id`, `what`: `eat`, `sleep`, `pastime`, `work`, `walk`, `look_around` or `go_out`; `place_id`; `with_ids`, family awake in the same building).
- **Invitation** (D-063): at most one, in the state's `invitation` field, `{}` when none: `guest_id`, `inviter_id`, `household_id`, `at` (absolute minute expected), `status` (`pending`, `coming`, `visiting`), `ends_at`. Saves made before M1-C have no such field and load with none. The week summary is computed from these alone.
- **`main_character_id`** and **`day_off`** (D-071, P-049): the person the player plays (`""` for none) and `{day, reason}` for a day they are not going to work (`{}` for none). Saves made before M1-E have neither and load with none.
- **`life`** (P-055): what life events remember: `since`, `partners`, `ill`, `looking` (for work), `courting`, `expecting`, `vacant`, `leaving`, `gone_people`, `gone_households`, `choice` (the one waiting, or `{}`), `last_choice_day`, `asked`, `arrived`, `next_id`. Left out of a save when empty, as on Fixture Street; a Maynard save made before M2 is given one on loading. **`living_on`** is saved, as true, only while time is being passed over.
- **`last_abstract_day`** is the last day advanced at the abstract level. Wages for a day are settled at midnight only if that day was followed minute by minute, so a day is never paid twice.
- **No fractional numbers anywhere in state.**

**A save** is JSON text: `format_version`, `engine_version`, `scenario_id`, `fingerprints` (a hash of every data file the world was built from), and `simulation` (clock; random-stream seeds and states as text, with the seeding method named; all people, households and relationships, with every field listed above; the event log and next event number; `last_abstract_day`; the pending `invitation`). Pending orders are saved with the person they were given to. On loading, every number is restored as a whole number, and changed data files are reported. The state hash is taken from this same form.

**Loading contract (D-047).** A save is loaded with `SaveGame.restore(text, world)`. It refuses, with a reason and without crashing, text that is not a save, a different format version, a save missing any required part (`format_version`, `scenario_id`, `fingerprints`, `simulation`, and within `simulation` the `clock`, `rng` and `state` sections with their fields), and a save from a different scenario. A save whose data fingerprints differ still loads, and the differing files are listed for the caller to act on.
