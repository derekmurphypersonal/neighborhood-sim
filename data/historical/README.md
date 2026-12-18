# data/historical

Sourced records about the real Linden: streets, parcels, buildings (exteriors), establishments, institutions, timeline events and pattern tables. Nothing here is ever modified by the running game (D-023).

Rules, enforced by the validator (`game/sim/io/data_validator.gd`, run by `game/tools/validate_data.gd`):

- Every file is `{"layer": "historical", "records": [...]}`.
- Every record has `provenance` with status `verified`, `probable` or `hypothesis`, at least one source registered in `docs/research/SOURCES.md` that is not a tertiary source, and at least one finding logged in `docs/research/FINDINGS.md` (each source entry names its `finding_id`).
- A `hypothesis` states its reasoning.
- A field less certain than its record has its own block in `field_provenance`, under the same rules.
- Every area under `areas/` must load through the world loader without errors.

## What is here

### `areas/maynard_street/`: the Oliver St. end of Maynard St.

The first researched area (D-037, D-066, D-069), read from Sanborn sheet 62 of the Malden volume corrected to March 1951, with the changes shown on the 1957 sheet (Library of Congress, S-SANBORN-LOC-IIIF, read against the 1951 key, S-SANBORN-KEY-1951). Findings F-059 to F-070. The fictional scenario `maynard_street_spring_1950` (in `data/fiction/scenarios/`) uses it and is the game New game starts; the area record also carries the wording the interface uses to say where the records come from and the Library of Congress credit line (P-043).

| File | What it holds |
|---|---|
| `area.json` | The area record (name, boundary, coordinate reference) and three exits |
| `streets.json` | Maynard St. and Oliver St., each printed 40 ft wide |
| `lots.json` | 22 lots: rows N1–N10 (Sanborn block 24) and the vacant lot between N9 and N10; S1–S10 (block 25), where 67 and 73 share one outline; the lot of No. 63 as redrawn by 1957; the store lot at 178 Oliver St. (block 27) |
| `buildings.json` | 25 buildings: 16 dwellings (No. 63 only from 1957), 8 garages, and the store at 178 Oliver St. |

**How to read it.**

- **Coordinates** are feet in a local frame: origin where the centre lines of Maynard St. and Oliver St. cross; x along Maynard St. away from Oliver St.; y across Maynard St. toward block 25 (block 24 has negative y). The frame and the pixel-to-feet scales are stated in the area record's `coordinate_reference` and in `research/sanborn/maynard_measure.py`, which holds every reading (P-034, F-066). The labels "N" and "S" for the rows come from the confirmation worksheet; by the sheet's own north arrow, block 24 is actually on the east side of the street (F-066).
- **What is fact, what is hypothesis.** The record-level status says how the record's identity is known: the use, stories, construction, roof and numbers read with high confidence are `verified` (Derek confirmed the readings in general, D-066). `field_provenance` overrides it per field: every measured shape (`centerline`, `boundary`, `footprint`) is `probable` (measured by Claude, not checked by a person; scale uncertain by up to about 7% across the street); medium-confidence elements are `probable`; `porches` read from dashed outlines are a `hypothesis`; and every record's presence on the game's start date in April 1950 is a `hypothesis` (shown in March 1951, not dated by the map).
- **Footprints** are the largest rectangle inside each building's solid outline (P-035). Rear parts, wings, bays and dashed outlines are described in `mapped_details`, not drawn.
- **Changes over the decade** are dated without inventing a year: No. 63 and its lot appear "after March 1951, by 1957", and the garage on the lot marked "A1" is gone by 1957 (`between_sources`, with `from_bounds` / `to_bounds`). A scenario uses the records valid on its start date (P-038); `WorldLoader.load_area` without a date loads every record.
- **Not documented, and not here:** who lived in any house, how many households each held, interiors, colours, lot dimensions, the meaning of the "A1" and "J." labels (kept as printed), and the store's name, trade and opening hours. The store's label, "Store, 178 Oliver St.", is a description, not a name. Anything of this kind the game needs is fiction and lives outside this directory.
