# M1-E: Your life at 62 Maynard

Status: 2026-12-22. The direction is Derek's (D-070 to D-073). The details below were proposals P-048 to P-053, confirmed as D-093 to D-098. This file is the specification for M1-E; where the code ends up different, change this file in the same commit.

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
- Any job, relation or trait is open to anyone (jobs from 18; "Retired" is offered from 50). The game makes no claim about who did what in 1950 (Q-006 stays open), and the screen offers no historical statistics.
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

If the family's wages would not cover its rent, food and bills (nobody earns, or not enough for so many), the household gets an invented weekly income that makes up the difference with $2.00 to spare, so that every family can live. The pantry starts with 7 meals a person.

A spouse is at least 18, a child is younger than the main character and a parent older; nothing else about relations is checked. The occupation of anyone under 18 comes from their age whatever the record says. `problems()` accepts whole numbers that a JSON reader has turned into decimals. If `apply()` is given a family with problems, the copy it returns has them in `errors` and is not to be played. People of a created family have IDs `<household id>_m1` to `_m6`, in the order of the list. The scenario's own Dellows are the same family with fixed dates of birth; Helen, with office work in the mornings, is the main character.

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

### How it was built where this left room

- **The game starts at 07:00** on Maynard Street, when the street is up. The main character starts a little hungry and short of company, so breakfast and a hello are worth something.
- **The first day is for moving in.** Someone with a job has it off, with no work missed and no pay for it; work begins with the next working day.
- **A stay is half an hour.** After a walk, a look round the store or "stop", the main character stays 30 minutes before bedtime or hunger can call them away; then only what is pressing moves them. Work calls them from anything begun before it was time to leave, except a meal, shopping or a talk. Something the player starts after that time is the player's choice, and they go in late.
- **Also pressing:** a guest who is due (they go home ten minutes before, if doing nothing else) and Sunday dinner if they are at home.
- **At work** the only orders are "take the rest of the day off" and inviting someone. Leaving early still earns the day after four hours.
- **Going to talk** follows the other person wherever they go for up to an hour, waits if they are talking with someone else, knocks if they are indoors, and goes in if they are in the store or are family at home. Nobody else holds the main character up on the way. A neighbor just talked with is left alone for 30 minutes. What the other person was on the way to do, they take up again afterwards.
- **How a talk goes:** the usual roll for the other person, plus an amount for the approach and each of their traits (`approach_*` in `data/tuning/daily_life.json`). Warm and prickly people like a friendly chat best, quiet ones (homebody) being asked about themselves, outgoing ones a joke; jokes and questions go badly with prickly people. Both sides' regard changes by the same amount, so that the player can see how it went. The event says `well` (+5 or more), `fine` or `flat` (0 or less). A talk of less than 8 minutes counts in proportion.
- **Neighbors greet; you choose** (D-114, P-064). Someone who would have fallen into talk with the main character says hello instead, or knocks if they are at the door (`greeted` events, each neighbor at most once in `talk_cooldown_minutes`; `WorldState.greetings`). A hello changes nothing and is not yet a meeting. So company comes only from talks the player starts.
- **Friends are made by you.** While time is passed over the main character does fall into talk, but such talks raise regard no further than `away_regard_cap` and never lower it. An invitation the player made counts in full.
- **What friends do** (`sim/systems/friends.gd`, `WorldState.friends`; rates in `data/tuning/life.json`). A friend is a grown-up neighbor on Friend terms both ways. Every few days one who finds you at home and free walks over, knocks and waits 20 minutes: with six meals if the family is ill or has less than a day's food and theirs can be spared; otherwise to say hello, or with a favor to ask (`data/fiction/life/favors.json`, a choice like any other; never while time is passed over). `ask_in` brings them in for an hour, by the same rules as an invited guest. In a talk a friend passes on the latest turn in some other neighbor's life, once, if it is under ten days old. A leaking sink, a silent radio and an outgrown coat can be answered by asking a friend.
- **What people care about** (D-115, P-065; `sim/systems/confidences.gd`, `WorldState.known`). A talk of full length that did not go flat brings out the next thing: always when asking about them, in under half of friendly chats, never with a joke. First an interest, then a hope (Friendly), a second interest, and a worry (Friend). An `approach` can then be the ID of something known. Talking of it adds 4 to how the talk goes if it is not the same subject as yesterday. A hope or worry can be asked after every three days; the third time it is settled (`turned_out_well`) and both think 10 better of each other. Who cares about what is worked out from the seed, not stored; only what has been learned is.
- **Evenings with the family** (P-066; `sim/systems/family_life.gd`, `WorldState.family`). A meal finished at home after five with family there is supper: one line from `family_talk.json`, never the same within 40 days. `gather` brings everyone at home and awake to the living room for 45 minutes, once an evening between six and half past nine. Requests (`requests.json`) are choices like any other, asked in the evening while you are at home, never while time is passed over.
- **Things for the house** (P-067; `sim/systems/household_things.gd`, `WorldState.things`): orders `save_for`, `put_by`, `take_back` and `buy`. When enough is put by the game asks. A page, "For the house", from the Family panel or the living room.
- **Very hungry** (P-051) means below 12 in 100. It applies to everyone on every street.
- **Nobody walks through walls.** The main character's walks go by the street when they are long and round buildings always; a click on a building ends beside it.
- **Asking the family** takes no time and does not interrupt anything. Groceries needs someone of 16 or more. The very young cannot be asked.

## 5. The story: settling in

A short chapter for the first week, in `data/fiction/story/`, read by `game/sim/reports/story.gd`, which like every report changes nothing (D-054).

- `current(state, world, clock) -> Dictionary`: `{chapter, day_title, steps: [{id, title, why, how, done, can_do_now, target: {kind, id}}], next_id}`. At most three steps are shown at a time and exactly one is "next": the first that can be done now. `target` lets the view point at the place or person.
- Steps are judged from the event log and current state only. Where the log lacks something a step needs (the main character ate, went out, went to work), the simulation logs it for the main character only.
- Steps not done carry over quietly for a few days; nothing is failed or lost. The chapter closes after day ten, or when the player passes over three days or more (`time_passed` in the log, P-064), and the daily suggestions take over. Later steps never require an earlier one.
- Steps suit the family: no "supper with your family" for someone living alone, no "go to work" for someone without a job.
- The first steps teach the controls by doing: have breakfast; step outside; say hello to a neighbor who is out; buy groceries. Then the week: learn a few names; see someone a second time; have a neighbor over; a Sunday with the family.
- After the chapter, each day offers two or three light suggestions from the existing goals, with the same shape.
- All of it is invented and says nothing about real events or people on Maynard Street.

### As built

- The first day has four steps; the fourth (groceries) comes up when the first is done. Later days have one or two each. A step done early, before its day, is not mentioned again.
- When the day's steps are done, suggestions follow at once, during the chapter too, and one more for each that is done; after the last comes "The rest of the day is yours", so there is always a next. A suggestion much like a coming step waits for that step's day, and one with `rest_days` is not made again within that many days of being done. If a neighbor has run short of food and the pantry can spare some, that comes first.
- `how` changes with the situation: the person is outdoors, indoors or in the store; the store is shut and when it opens; nobody is up; the main character is at work. `can_do_now` is false when the step has to wait.
- The person pointed at is someone who can be talked with at that moment: outdoors rather than in, grown-ups before children, near No. 62 before far, so that the choice does not jump about as the main character walks; whoever they are already walking to is kept.
- `target.kind` is `person`, `building` or `room` (a room at home). For bringing meals the target also has `household_id`, since a house may hold two households.
- The steps, in order: breakfast; step outside; say hello; groceries (Monday); go to work, or a pastime for someone without a job; learn three names (Tuesday); see someone a second time; ask something of the family (Wednesday); ask about someone or share a joke; catch up with the family (Thursday); have a neighbor over (Friday); get friendly with someone (Saturday); a meal with the family, or a call for someone living alone (Sunday).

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

### As built

- **Home is one of the six buttons, and shares its place** with Family, Neighbors and News, beside the story card: one thing open there at a time. The middle of the street's view moves over so that your house stays in sight. The home opens by itself when you come in and closes when you go out; put away, it stays away until you next come in. This week and Menu are large sheets.
- **The clock** starts by itself with the first thing the player does. It stands still while the action menu, a sheet, settings or the question about work is open. "Fast" is 10 minutes a second, key 3 is 60, "Skip ahead" 120. What only takes time goes by quicker than standing about: a meal, the shopping or a pastime at 5 minutes a second at normal speed, a conversation of yours always at 3. While you walk the clock slows, so that you are seen to walk (about 45 feet a real second at normal speed, 150 at fast); the simulation's own walking speed is unchanged. These rates are presentation, in `pace.gd`.
- **Changing your mind on the way:** a minute's walk is simulated at once but shown as it goes, so an order given partway carries `walked_percent` (0 to 100) and you turn where you are seen to be. Orders begin at once rather than at the next minute.
- **Steering by hand** (D-113, P-063): the arrow keys walk the main character toward that side of the screen for as long as they are held, at the speed walks are seen at; two together follow the lines the streets are drawn on. Each frame the screen gives a `steer` order with the spot reached, worked out by `Footpaths.step()`, which slides along walls and never enters a building or leaves the area. An order changes only where they are; time goes by at the pace of any walk. Pushing at your own door, or the open store's, goes in. Indoors one press is one move: `stand_in` the room on that side, without starting to eat or sleep there, or `step_out` (from the front room by right or down; from the store by any arrow). When something else begins, such as a neighbor's hello or time for work, the arrows do nothing until let go; pressed again in a talk, they end it, as a click does. Asleep or shopping they do nothing. W, A, S, D and dragging still move the view.
- **One key** (D-114, P-064): E, or Enter, does what is in front of you, and a button over your card says what that is: answer the door, talk with the nearest person within 12 feet, go in at your own or the store's door, knock at a house, eat in the kitchen, lie down in the bedroom, buy groceries, or enjoy a pastime. Where there is a choice it opens the menu, with up and down to move and E to choose. What it offers is worked out in `action_choices.gd` (`nearby()`).
- **While a menu is open the camera holds still,** so the menu stays beside what it is about.
- **Slowing down:** as soon as you run out of things to do in fast time, the clock goes to normal speed. If the player then chooses fast again, it runs two hours before slowing again.
- **The question about work** comes 12 minutes before leaving time, once a working day. Answered in the middle of a talk, a meal or the shopping, you finish first and then go.
- **The one menu:** talking to someone who cannot be talked with shows one greyed "Talk" with the reason. "Invite over" appears once you have met. "Bring meals" appears only when that household needs them. A house lists "Call on (name)" for those at home who would answer; if nobody would, it says why. Choosing it shows the three ways to talk.
- **While you are doing the next step already,** the story card says so instead of telling you to click ("Going to see Betty..."), and a step that must wait because you are not hungry or tired says that.
- **How a talk went** is a card above yours for seven seconds: a sentence, and the new word for how you stand when it changed. When they liked it but you came away cooler, it says so.
- **Needs** show a low one in red with a short sentence below 35 in 100.
- **News** calls the main character "you" and tells how talks went in words. Numbers for regard and needs are only on the pages about people.
- **The weekly paper** is about the main character's week, whom they know and the money at home. The things to try are no longer on screen; the story's daily suggestions took their place.
- **A game without a main character** (Fixture Street, saves from before M1-E) is given one when it is shown: the first adult of the player's household. Their settling-in story starts from that day.
- **Gone:** choosing among family members (Tab), the mini-map, the postcard view (V), the label key (L; "Names on the street" is a setting), folding cards, story cards.

## 7. Proposals in this file

P-048 the family record and `family.gd` (§3) · P-049 the main character's orders and habits (§4) · P-050 conversation approaches (§4) · P-051 very hungry people end talks (§4) · P-052 the settling-in story (§5) · P-053 the simplified screen (§6) · P-063 steering by hand (§6 "As built")
