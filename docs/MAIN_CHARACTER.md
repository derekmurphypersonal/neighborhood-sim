# M1-E: Your life at 62 Maynard

Status: 2026-12-22. The direction is Derek's (D-070 to D-073). The details below are proposals P-048 to P-053 until he confirms them. This file is the specification for M1-E; where the code ends up different, change this file in the same commit.

## 1. Why

Derek, after playing Maynard Street: "It's confusing as it is right now." Asked what was confusing, he chose three things:

1. **Not knowing what to do.** There is no purpose or next step.
2. **Too much on screen.**
3. **Not knowing who I am.** The player's person is lost among 53 residents.

The answer is one main character, whom the player creates, at 62 Maynard St., with their family. The camera, the panels, the story and the controls all follow that person.

**The test for every choice below:** a first-time player, thirty seconds after moving in, can say who they are, what to do next, and how to do it, without reading help.

## 2. What the player does

1. **Create** a main character and family (§3).
2. **Move in** at 62 Maynard St. on Monday 3 April 1950. They are new to the street, so every neighbor is a stranger.
3. **Play one person** (§4). Click somewhere to walk there; click a person, a building or a room for what can be done with it. It happens at once.
4. **Follow the story** (§5): one clear next step at a time.
5. Live alongside the **family**, who lead their own days and can be asked for things (§4).

## 3. Creating a character and family (D-073)

Main character: first and family name, age, man or woman, look (skin, hair style and colour, clothes colour), up to two personality traits, and a job. Then up to five family members: name, relation, age, man or woman, look. Members also get traits and an occupation, with sensible defaults the player may change.

- Everything has a good default and there is a "Surprise me", so a player can start in seconds.
- Any job, relation or trait is open to anyone. The game makes no claim about who did what in 1950 (Q-006 stays open), and the screen offers no historical statistics.
- Jobs are invented and generic; none names a real employer.
- Names typed by the player are the player's own. The offered names come from `data/fiction/names.json`.

### The family record (contract between the creation screen and the simulation)

```json
{
  "family_name": "Dellow",
  "members": [
    {"given_name": "Helen", "role": "self", "sex": "female", "age": 33,
     "job_id": "job_office", "traits": ["warm"],
     "look": {"skin": 1, "hair": 2, "hair_color": 0, "clothes": 3}}
  ]
}
```

- `members[0]` is the main character, `role` `self`, aged 18 to 75. At most six members in all.
- `role`: `self`, `spouse`, `child`, `parent`, `sibling`, `relative`, `friend`.
- `sex`: `female` or `male`. Drawing and pronouns only; no rule reads it.
- `look`: whole-number indexes. Counts: skin 6, hair 8, hair_color 7, clothes 10. The view owns what each index looks like.
- `traits`: zero to two of the traits the game already has. `outgoing` and `homebody` exclude each other, as do `warm` and `prickly`.
- `job_id`: an ID from `data/fiction/jobs.json`. School-age children and the very young get theirs from age, not choice.
- Names: 1 to 20 characters after trimming.

`game/sim/family.gd`:

- `default_family(world) -> Dictionary`: the ready-made family (the Dellows). Used by tools and tests, and as the creation screen's starting point.
- `problems(family, world) -> Array[String]`: plain sentences, empty when valid.
- `job_choices(world, age) -> Array`: `[{id, name, note}]` offered at that age.
- `apply(world, family) -> Dictionary`: a copy of the world in which the player's household is this family. `Simulation.new_game()` then works as before. The shared world is never altered.

A birth date is worked out from the age and the member's place in the list, with no random draw, and is never on or within a week after the start date by accident of rounding.

If nobody in the family earns, the household gets a small invented weekly income so that it can live.

## 4. One person to play

`state.main_character_id` names them. It is `""` on Fixture Street and in saves made before M1-E, where everything works as it did.

When it is set:

- **Only the main character takes orders.** An order acts at once: it replaces what they were doing, including a conversation, which is settled for the time it had. (Supersedes D-043 for the main character only.)
- **Orders:** walk to any point; go to a house's front; enter, look around or shop at the store; talk to someone; and at home eat, sleep, or enjoy a pastime. Also bring meals and invite, as now; go to work; take today off; stop what I'm doing.
- **Left alone, they stay where the player put them**, and only see to what is pressing: eat when hungry, sleep at bedtime, go to work. They do not wander, visit or shop on their own. Neighbors may still walk up and talk.
- **Work is a choice.** Shortly before it is time to leave, the view asks: go to work, or take the day off and lose the day's pay. In an unattended run they go.
- **Conversations have an approach**, chosen when starting one: *Friendly chat*, *Ask about them*, or *Share a joke*. How well it goes depends on the other person's traits, which the player learns by trying. Tuned and invented.
- **Family members are asked, not ordered.** Within reach (same building, or near outdoors) the main character can ask one to go to the store for groceries, come home, or go out for some air. They do it unless asleep, away, or too young, and say so if not.
- **Nobody starves in conversation.** Anyone whose hunger is very low ends the talk and does not start another (answers the Alice Juneberry question, `M1_PLAYTEST.md` §7).

## 5. The story: settling in

A short chapter for the first week, in `data/fiction/story/`, read by `game/sim/reports/story.gd`, which like every report changes nothing (D-054).

- `current(state, world, clock) -> Dictionary`: `{chapter, day_title, steps: [{id, title, why, how, done, target: {kind, id}}], next_id}`. At most three steps a day and exactly one is "next". `target` lets the view point at the place or person.
- Steps are judged from the event log and current state only. Where the log lacks something a step needs (the main character ate, went out, went to work), the simulation logs it for the main character only.
- Steps not done carry over quietly; nothing is failed or lost. Later steps never require an earlier one.
- Steps suit the family: no "supper with your family" for someone living alone, no "go to work" for someone without a job.
- The first steps teach the controls by doing: have breakfast; step outside; say hello to a neighbor who is out; buy groceries. Then the week: learn a few names; see someone a second time; have a neighbor over; a Sunday with the family.
- After the chapter, each day offers two or three light suggestions from the existing goals, with the same shape.
- All of it is invented and says nothing about real events or people on Maynard Street.

## 6. What is on screen

| Always | Behind one click | Gone from the main view |
|---|---|---|
| The street, filling the screen, starting close on 62 Maynard and following the main character | **Family**: who they are, where they are, ask them | The household tabs and neighbors list as permanent panels |
| Top left: the time, day, and pause / play / fast | **Neighbors**: people you have met, warmest first | The permanent event feed (one-line notices instead) |
| Bottom left: the main character's portrait, name, what they are doing, four small need meters, money | **News**: the event feed | Bubbles over everyone (only the main character, who they are with, and whoever is under the pointer) |
| Top right: the story card, with the one next step and a "Show me" | **Home**: the cutaway | "N inside" badges except on hover |
| The place badge (D-035, P-043) | Menu, help, settings | The seven-item goals list |

- **You are easy to find.** The main character has a clear marker and is drawn a little stronger; when indoors the building is marked and, at home, the home view opens large by itself, with the rooms as the place to click.
- **Clicking always does something visible**: ground walks there; a person, building or room opens a small menu of what can be done, with a reason beside anything that cannot.
- **Skip ahead** appears while the main character is asleep or at work, and runs fast until they are up, back, or something needs the player.
- **Results are said plainly**: "Alice enjoyed that. You're getting friendlier.", not "+5 / +3". Numbers stay on the About page.

## 7. Proposals in this file

P-048 the family record and `family.gd` (§3) · P-049 the main character's orders and habits (§4) · P-050 conversation approaches (§4) · P-051 very hungry people end talks (§4) · P-052 the settling-in story (§5) · P-053 the simplified screen (§6)
